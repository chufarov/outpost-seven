"""Measure exact exported game's functional headless run (not GPU or Windows)."""
import subprocess, os, time, resource, json, pathlib, sys
p=pathlib.Path(__file__).resolve().parents[1]
pack=pathlib.Path(sys.argv[1]).resolve() if len(sys.argv)>1 else p/'builds08/OutpostSeven.pck'
env=os.environ.copy()
env.update(XDG_DATA_HOME='/tmp/post8-final-pck-data',XDG_CONFIG_HOME='/tmp/post8-final-pck-config',XDG_CACHE_HOME='/tmp/post8-final-pck-cache')
cmd=['godot','--headless','--main-pack',str(pack),'--fixed-fps','60','--','--qa-stage07','--qa-stage03','--qa-stage04']
start=time.monotonic()
with (p/'docs/stage08_release_pck_qa.log').open('w') as f:
 try:r=subprocess.run(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=900);code=r.returncode
 except subprocess.TimeoutExpired:code=124;f.write('\nQA_TIMEOUT\n')
ru=resource.getrusage(resource.RUSAGE_CHILDREN)
report={'exit_code':code,'elapsed_seconds':time.monotonic()-start,'peak_rss_kib':ru.ru_maxrss,'user_seconds':ru.ru_utime,'system_seconds':ru.ru_stime,'mode':'Linux headless exact Windows PCK, no hardware GPU/Windows FPS claim'}
(p/'docs/stage08_release_process.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report));raise SystemExit(code)
