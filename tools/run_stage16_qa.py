"""Regression suite on exact PCK. Fixed FPS controls simulated frame steps, not physical hardware FPS."""
from pathlib import Path
import concurrent.futures,subprocess,sys,os,time,json,re
pack=Path(sys.argv[1]).resolve();out=Path(sys.argv[2]).resolve();out.mkdir(parents=True,exist_ok=True)
cases=[('contact',f,'test_stage16_contact',[]) for f in (20,30,60,120)]+[
 ('character',60,'test_stage15_character',[]),('rider',60,'test_stage13_rider',[]),
 ('driver',60,'test_stage10_driver',[]),('driver_arms',60,'test_stage10_driver_fullarm',[]),
 ('chase',60,'test_stage12_chase_camera',[]),('locomotion',60,'test_stage14_locomotion',[]),
 ('winter_walk',60,'test_stage14_locomotion',['--winter']),('interaction',60,'test_interaction_selector',[]),
 ('freedom',60,'test_stage08_freedom',[]),('coffee',60,'test_stage08_repeat_coffee',[]),
 ('placement',60,'test_free_item_placement',[]),('rescue',60,'test_rescue_focused',[]),
 ('legacy_full_day',60,None,['--legacy-character','--qa-stage07','--qa-stage03','--qa-stage04'])
]
def run(case):
 name,fps,script,extra=case;key=f'{name}_{fps}';d=out/key;d.mkdir(exist_ok=True);env=os.environ.copy()
 for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]:
  (d/v).mkdir(exist_ok=True);env[k]=str(d/v)
 args=['godot','--headless','--main-pack',str(pack),'--fixed-fps',str(fps)]
 if script:args+=['--script',f'res://tests/{script}.gd']
 args+=['--','--qa-stage16','--profile=0']+extra
 start=time.monotonic()
 with (d/'qa.log').open('w') as f:
  try:r=subprocess.run(args,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=240);code=r.returncode
  except subprocess.TimeoutExpired:code=124;f.write('\nQA_TIMEOUT\n')
 log=(d/'qa.log').read_text();tail=[x for x in log.splitlines() if re.search(r'\b[A-Z_0-9]+\s+\d+/\d+',x)][-4:]
 row={'case':key,'exit':code,'elapsed_seconds':time.monotonic()-start,'summaries':tail,'pass':code==0 and 'FAIL ' not in log and 'SCRIPT ERROR:' not in log}
 print(row,flush=True);return row
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as ex:rows=list(ex.map(run,cases))
(Path(__file__).resolve().parents[1]/'docs/stage16_exact_qa.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2))
if not all(x['pass'] for x in rows):sys.exit(1)
