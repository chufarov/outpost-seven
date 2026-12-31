"""Exact exported package regressions. fixed-fps is simulation, not hardware FPS."""
from pathlib import Path
import concurrent.futures, json, os, re, subprocess, sys, time
p=Path(sys.argv[1]).resolve();out=Path(sys.argv[2]).resolve();out.mkdir(parents=True,exist_ok=True)
cases=(
[('easy',f,'test_stage17_easy_drive','STAGE17_EASY_DRIVE 60/60',[]) for f in (20,30,60,120)] +
[('modes',f,'test_stage17_vehicle_modes','STAGE17_VEHICLE_MODES 77/77',[]) for f in (20,30,60,120)] +
[('objective',60,'test_stage17_objectives','STAGE17_OBJECTIVES 64/64',[]),
 ('surface',60,'test_stage18_surface','STAGE18_SURFACE 831/831',[]),
 ('render_scale',60,'test_stage19_render_scale','STAGE19_RENDER_SCALE 13/13',[]),
 ('clothing22',60,'test_stage22_clothing','STAGE22_CLOTHING checks=29 passed=29 failed=0',[]),
 ('bindings22',60,'test_stage22_material_bindings','STAGE22_BINDINGS 18/18',[]),
 ('menu22',60,'test_stage22_menu_weather','STAGE22_MENU_WEATHER 10/10',[]),
 ('interior23',60,'test_stage23_interior','STAGE23_INTERIOR 10/10',[]),
 ('household23',60,'test_stage23_household','STAGE23_HOUSEHOLD checks=26 passed=26 failed=0',[]),
 ('household_integration23',60,'test_stage23_household_integration','STAGE23_HOUSEHOLD_INTEGRATION 50/50',[]),
 ('household_rays23',60,'test_stage23_household_rays','STAGE23_HOUSEHOLD_RAYS 11/11',[]),
 ('weather21',60,'test_stage21_weather','STAGE21_WEATHER 23/23',[]),
 ('lighting21',60,'test_stage21_lighting','STAGE21_LIGHTING 23/23',[]),
 ('mechanics20',60,'test_stage20_mechanics','STAGE20_MECHANICS 23/23',[]),
 *[('dashboard20',f,'test_stage20_dashboard','STAGE20_DASHBOARD 18/18',[]) for f in (20,30,60,120)],
 ('footprints',60,'test_stage07_footprints','OUTPOST_FOOTPRINT_QA 7/7',[]),
 ('imprints',60,'test_stage19_imprints','STAGE19_IMPRINTS 16/16',[]),
 ('snow_lod',60,'test_stage19_snow_lod','STAGE19_SNOW_LOD 121/121',[]),
 ('forest19',60,'test_stage19_forest','FOREST19_QA 97/97',['--weather-static']),
 ('forest',60,'test_stage18_forest','FOREST_QA 36/36',[]),
 ('full_day',60,None,'OUTPOST_STAGE07_COMPLETE 348/348',['--qa-stage07','--qa-stage04','--qa-stage03']),
 ('manual',60,'test_stage10_driver','STAGE10_DRIVER 60/60',[]),
 ('rider',60,'test_stage13_rider','STAGE13_RIDER 59/59',[]),
 ('camera',60,'test_stage12_chase_camera','STAGE12_CAMERA 56/56',[]),
 ('character',60,'test_stage15_character','STAGE15_CHARACTER 132/132',[]),
 ('contact',60,'test_stage16_contact','STAGE16_CONTACT 72/72',[]),
 ('vehicle',60,'test_snowmobile','25/25',[]),
 ('locomotion',60,'test_stage14_locomotion','25/25',[]),
 ('settings',60,'test_interaction_settings','17/17',[]),
 ('entry24',60,'test_stage24_entry_frame','STAGE24_ENTRY_FRAME 50/50',[]),
 ('hands24',60,'test_stage24_hand_contact','STAGE24_HAND_CONTACT 41/41',[]),
 ('lee25',60,'lee25_qa','LEE25_QA 37/37',[]),
 ('ice25',60,'test_stage25_ice','STAGE25_ICE 28/28',[]),
 ('rescue_save25',60,'test_stage25_rescue_save','STAGE25_RESCUE_SAVE 20/20',[]),
 ('transport25',60,'test_stage25_transport','STAGE25_TRANSPORT 22/22',[]),
 ('porch25',60,'test_stage25_entry_porch','STAGE25_PORCH 31/31',[]),
 ('shore25',60,'test_stage25_shore','STAGE25_SHORE 9/9',[]),
 ('cabin_audio26',60,'test_stage26_cabin_audio','STAGE26_CABIN_AUDIO 21/21',[]),
 ('wind_stereo26',60,'test_stage26_wind_stereo','STAGE26_WIND_STEREO 7/7',[]),
 ('team25',60,'test_stage25_team','STAGE25_TEAM 27/27',[]),
 ('convoy_shutdown25',60,'test_stage25_convoy_shutdown','STAGE25_CONVOY_SHUTDOWN 5/5',[]),
 *[('foley26',f,'test_stage26_drive_foley','STAGE26_DRIVE_FOLEY 42/42',[]) for f in (20,30,60,120)],
 ('engine_pcm26',0,'test_stage26_engine_pcm','STAGE26_ENGINE_PCM 9/9',[]),
 ('main_menu',60,'test_main_menu','OUTPOST_MENU_QA 20/20',[]),
 ('title27',60,'test_stage27_title','STAGE27_TITLE 21/21',[]),
 ('hud27',60,'test_stage27_hud','STAGE27_HUD 12/12',[]),
 ('skyline26',60,'test_stage26_skyline','STAGE26_SKYLINE 9/9',[]),
 ('launch_video28',60,'test_stage28_launch_video','STAGE28_LAUNCH_VIDEO 11/11',[]),
 ('title_new28',60,'test_stage28_station_title','STAGE28_TITLE 25/25',[]),
 ('title_continue28',60,'test_stage28_station_title','STAGE28_TITLE 28/28',['--test-continue']),
 ('cabin_shadow28',60,'test_stage28_cabin_shadow','STAGE28_CABIN_SHADOW 33/33',[]),
 ('rescue_lifetime28',60,'test_stage28_rescue_lifetime','STAGE28_RESCUE_LIFETIME 30/30',[])])
def go(c):
 name,f,script,expect,extra=c;key=f'{name}_{f}';d=out/key;d.mkdir(exist_ok=True);env=os.environ.copy()
 for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]:
  (d/v).mkdir(exist_ok=True);env[k]=str(d/v)
 args=['godot','--headless','--audio-driver','Dummy','--main-pack',str(p)]+(['--fixed-fps',str(f)] if f else ['--max-fps','120'])
 if script:args+=['--script',f'res://tests/{script}.gd']
 args+=['--']+(extra if script=='test_stage28_station_title' else ['--qa-stage22','--profile=0']+extra);t=time.monotonic()
 with (d/'qa.log').open('w') as log:
  try:r=subprocess.run(args,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=240);code=r.returncode
  except subprocess.TimeoutExpired:code=124;log.write('TIMEOUT\n')
 text=(d/'qa.log').read_text();rows=[x for x in text.splitlines() if re.search(r'\b[A-Z_0-9]+\s+\d+/\d+',x)][-5:]
 row={'case':key,'exit':code,'elapsed':time.monotonic()-t,'summaries':rows,'pass':code==0 and expect in text and not re.search(r'FAIL |SCRIPT ERROR:|Parse Error|ObjectDB instances were leaked',text)}
 print(row,flush=True);return row
with concurrent.futures.ThreadPoolExecutor(max_workers=int(os.environ.get("QA_WORKERS","2"))) as ex:rows=list(ex.map(go,cases))
(out/'results.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2))
if not all(x['pass'] for x in rows):sys.exit(1)
