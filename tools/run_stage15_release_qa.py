"""Run exact PCK regression cases under Linux Godot; fixed FPS are simulation rates, not GPU benchmarks."""
import pathlib,os,subprocess,sys,json,time,resource
ROOT=pathlib.Path(__file__).resolve().parents[1];pack=pathlib.Path(sys.argv[1]).resolve();test=sys.argv[2];fps=int(sys.argv[3]) if len(sys.argv)>3 else 60
key=f'{test}_{fps}';env=os.environ.copy();base=pathlib.Path('/tmp/post15/exact')/key
for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]: (base/v).mkdir(parents=True,exist_ok=True);env[k]=str(base/v)
cmd=['godot','--headless','--main-pack',str(pack),'--fixed-fps',str(fps)]
if test.startswith('full'):
 cmd+=['--','--qa-stage07','--qa-stage03','--qa-stage04','--profile=0'];
 if test=='full_legacy':cmd+=['--legacy-character']
else:
 scripts={'character':'test_stage15_character','rider':'test_stage13_rider','walk':'test_stage14_locomotion','walk_winter':'test_stage14_locomotion','chase':'test_stage12_chase_camera','integration':'test_stage09_integration','old_hand':'test_stage06_integration','driver':'test_stage10_driver','driver_fullarm':'test_stage10_driver_fullarm','player':'test_player','snowmobile':'test_snowmobile','selector':'test_interaction_selector','settings':'test_interaction_settings','placement':'test_free_item_placement','menu':'test_main_menu','rescue':'test_rescue_focused','evening':'test_stage07_evening','footprints':'test_stage07_footprints','freedom':'test_stage08_freedom','coffee':'test_stage08_repeat_coffee','hand_mesh':'test_stage06_hand'}
 cmd+=['--script',f'res://tests/{scripts[test]}.gd','--','--qa-stage15','--profile=0']
 if test=='walk_winter':cmd+=['--winter']
 if test in ['old_hand','hand_mesh']:cmd+=['--stage06-hand','--legacy-character']
 if test in ['driver','driver_fullarm']:cmd+=['--stage09-hand']
log=ROOT/'docs'/f'stage15_exact_{key}.log';start=time.monotonic()
with log.open('w') as f:
 try:r=subprocess.run(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=240);code=r.returncode
 except subprocess.TimeoutExpired:code=124;f.write('\nQA_TIMEOUT\n')
u=resource.getrusage(resource.RUSAGE_CHILDREN);report={'test':test,'fixed_sim_fps':fps,'exit_code':code,'elapsed_seconds':time.monotonic()-start,'peak_rss_kib':u.ru_maxrss,'user_seconds':u.ru_utime,'system_seconds':u.ru_stime,'scope':'Linux headless exact Windows PCK, no real GPU or Windows claim'}
(ROOT/'docs'/f'stage15_exact_{key}.json').write_text(json.dumps(report,indent=2));print(json.dumps(report));sys.exit(code)
