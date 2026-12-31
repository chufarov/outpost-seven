"""Three alternating sequential pairs on exact release PCKs. Headless logic/regression cost only."""
import os,subprocess,sys,pathlib,time,json,statistics,hashlib
P=pathlib.Path(__file__).resolve().parents[1];old=pathlib.Path(sys.argv[1]).resolve();new=pathlib.Path(sys.argv[2]).resolve();rows=[];cases={'rider':['--script','res://tests/test_stage13_rider.gd','--','--stage09-hand','--profile=0','--qa-stage15'],'full_day':['--','--stage09-hand','--profile=0','--qa-stage07','--qa-stage03','--qa-stage04']};root=pathlib.Path('/tmp/post15/bench');root.mkdir(exist_ok=True)
for case,args in cases.items():
 for pair,order in enumerate([['before','after'],['after','before'],['before','after']],1):
  for mode in order:
   p=old if mode=='before' else new;d=root/f'{case}_{pair}_{mode}';d.mkdir(exist_ok=True);env=os.environ.copy()
   for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]: (d/v).mkdir(exist_ok=True);env[k]=str(d/v)
   start=time.monotonic()
   with (d/'qa.log').open('w') as f:
    proc=subprocess.Popen(['godot','--headless','--main-pack',str(p),'--fixed-fps','60']+args,env=env,stdout=f,stderr=subprocess.STDOUT);_,status,u=os.wait4(proc.pid,0);proc.returncode=os.waitstatus_to_exitcode(status)
   log=(d/'qa.log').read_text();passed=('STAGE13_RIDER 59/59' if case=='rider' else 'OUTPOST_STAGE07_COMPLETE 348/348') in log;r={'case':case,'pair':pair,'mode':mode,'exit':proc.returncode,'pass':passed,'wall_seconds':time.monotonic()-start,'peak_rss_kib':u.ru_maxrss,'user_seconds':u.ru_utime,'system_seconds':u.ru_stime};rows.append(r);print(r,flush=True)
summary={c:{m:{k:statistics.median(r[k] for r in rows if r['case']==c and r['mode']==m) for k in ['wall_seconds','peak_rss_kib','user_seconds','system_seconds']} for m in ['before','after']} for c in cases};report={'scope':'sequential Linux headless exact release PCK; fixed sim FPS 60; full-day QA includes new pose settling, not GPU benchmarks','sha256':{'before':hashlib.sha256(old.read_bytes()).hexdigest(),'after':hashlib.sha256(new.read_bytes()).hexdigest()},'runs':rows,'median':summary};(P/'docs/stage15_paired_measurements.json').write_text(json.dumps(report,indent=2));print(summary)
