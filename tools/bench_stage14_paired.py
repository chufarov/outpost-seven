"""Sequential alternating paired headless regression benchmark, not hardware FPS."""
import json,pathlib,subprocess,os,statistics,time
root=pathlib.Path('/tmp/post14/bench');root.mkdir(exist_ok=True)
paths={'before':'../OutpostSeven/builds/OutpostSeven.pck','after':str(pathlib.Path('builds/OutpostSeven.pck').resolve())}
rows=[]
for i,order in enumerate([['before','after'],['after','before'],['before','after']],1):
 for mode in order:
  key=f'{i}_{mode}';d=root/key;d.mkdir(exist_ok=True)
  env=os.environ.copy()
  for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]:
   (d/v).mkdir(exist_ok=True);env[k]=str(d/v)
  with (d/'qa.log').open('w') as f:
   cmd=['godot','--headless','--main-pack',paths[mode],'--fixed-fps','60','--','--stage09-hand','--qa-stage07','--qa-stage03','--qa-stage04']
   start=time.monotonic();p=subprocess.Popen(cmd,env=env,stdout=f,stderr=subprocess.STDOUT);_,status,usage=os.wait4(p.pid,0);elapsed=time.monotonic()-start;p.returncode=os.waitstatus_to_exitcode(status)
  ok='OUTPOST_STAGE07_COMPLETE 348/348' in (d/'qa.log').read_text()
  row={'pair':i,'mode':mode,'exit':p.returncode,'pass348':ok,'wall_seconds':elapsed,'peak_rss_kib':usage.ru_maxrss,'user_seconds':usage.ru_utime,'system_seconds':usage.ru_stime}
  rows.append(row);print(row,flush=True)
summary={m:{k:statistics.median(r[k] for r in rows if r['mode']==m) for k in ['wall_seconds','peak_rss_kib','user_seconds','system_seconds']} for m in paths}
report={'scope':'sequential alternating exact Linux headless Windows PCK; no actual GPU FPS or Windows claim','runs':rows,'median':summary}
pathlib.Path('docs/stage14_paired_measurements.json').write_text(json.dumps(report,indent=2));print(summary)
