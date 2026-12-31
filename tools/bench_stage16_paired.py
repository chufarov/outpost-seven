"""Sequential paired timings on exact before/after PCKs, fixed simulation FPS, not GPU benchmarks."""
import os,subprocess,sys,pathlib,time,json,statistics,hashlib
P=pathlib.Path(__file__).resolve().parents[1];old=pathlib.Path(sys.argv[1]).resolve();new=pathlib.Path(sys.argv[2]).resolve();out=pathlib.Path(sys.argv[3]).resolve()
out.mkdir(parents=True,exist_ok=True)
rows=[]
for pair,order in enumerate([['before','after'],['after','before'],['before','after']],1):
 for mode in order:
  d=out/f'{pair}_{mode}';d.mkdir(exist_ok=True);env=os.environ.copy()
  for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]:
   (d/v).mkdir(exist_ok=True);env[k]=str(d/v)
  p=old if mode=='before' else new;start=time.monotonic()
  with (d/'qa.log').open('w') as f:
   proc=subprocess.Popen(['godot','--headless','--main-pack',str(p),'--fixed-fps','60','--','--stage09-hand','--profile=0','--qa-stage07','--qa-stage03','--qa-stage04'],env=env,stdout=f,stderr=subprocess.STDOUT);_,status,u=os.wait4(proc.pid,0);proc.returncode=os.waitstatus_to_exitcode(status)
  log=(d/'qa.log').read_text();row={'pair':pair,'mode':mode,'exit':proc.returncode,'pass':'OUTPOST_STAGE07_COMPLETE 348/348' in log,'wall_seconds':time.monotonic()-start,'peak_rss_kib':u.ru_maxrss}
  rows.append(row);print(row,flush=True)
summary={m:{k:statistics.median(r[k] for r in rows if r['mode']==m) for k in ['wall_seconds','peak_rss_kib']} for m in ['before','after']}
report={'scope':'sequential Linux headless exact release PCK; fixed sim FPS 60; full-day QA, not GPU benchmark','sha256':{'before':hashlib.sha256(old.read_bytes()).hexdigest(),'after':hashlib.sha256(new.read_bytes()).hexdigest()},'runs':rows,'median':summary};(P/'docs/stage16_paired_measurements.json').write_text(json.dumps(report,indent=2));print(summary)
if not all(r['pass'] and r['exit']==0 for r in rows):sys.exit(1)
