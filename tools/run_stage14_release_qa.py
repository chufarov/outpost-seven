"""Exact exported PCK functional tests. These are NOT Windows native or GPU benchmarks."""
import subprocess, os, time, resource, json, pathlib, sys
p=pathlib.Path(__file__).resolve().parents[1]
pack=pathlib.Path(sys.argv[1]).resolve() if len(sys.argv)>1 else p/'builds09/OutpostSeven.pck'
mode=sys.argv[2] if len(sys.argv)>2 else 'preview'
env=os.environ.copy()
env.update(XDG_DATA_HOME='/tmp/post14-pck-'+mode+'-data',XDG_CONFIG_HOME='/tmp/post14-pck-'+mode+'-config',XDG_CACHE_HOME='/tmp/post14-pck-'+mode+'-cache')
cmd=['godot','--headless','--main-pack',str(pack),'--fixed-fps','60']
if mode=="walk":cmd+=["--script","res://tests/test_stage14_locomotion.gd","--","--profile=0"]
elif mode=="walk_winter":cmd+=["--script","res://tests/test_stage14_locomotion.gd","--","--winter","--profile=0"]
elif mode=="player":cmd+=["--script","res://tests/test_player.gd"]
elif mode=="rider":cmd+=["--script","res://tests/test_stage13_rider.gd","--","--stage09-hand","--profile=0"]
elif mode=="rider_default":cmd+=["--script","res://tests/test_stage13_rider.gd","--","--profile=0"]
elif mode=="chase_default":cmd+=["--script","res://tests/test_stage12_chase_camera.gd","--","--profile=0"]
elif mode=="chase":cmd+=["--script","res://tests/test_stage12_chase_camera.gd","--","--stage09-hand","--profile=0"]
elif mode=="driver_preview":cmd+=["--script","res://tests/test_stage10_driver.gd","--","--stage09-hand","--profile=0"]
elif mode=="driver_default":cmd+=["--script","res://tests/test_stage10_driver.gd","--","--profile=0"]
elif mode=="integration":cmd+=['--script','res://tests/test_stage09_integration.gd','--','--stage09-hand']
else:
 cmd+=['--','--qa-stage07','--qa-stage03','--qa-stage04']
 if mode=='preview':cmd+=['--stage09-hand']
start=time.monotonic()
with (p/f'docs/stage14_release_{mode}_qa.log').open('w') as f:
 try:r=subprocess.run(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=900);code=r.returncode
 except subprocess.TimeoutExpired:code=124;f.write('\nQA_TIMEOUT\n')
ru=resource.getrusage(resource.RUSAGE_CHILDREN)
report={'exit_code':code,'elapsed_seconds':time.monotonic()-start,'peak_rss_kib':ru.ru_maxrss,'user_seconds':ru.ru_utime,'system_seconds':ru.ru_stime,'mode':'Linux headless exact Windows PCK, no hardware GPU/Windows FPS claim','test':mode}
(p/f'docs/stage14_release_{mode}_process.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report));raise SystemExit(code)
