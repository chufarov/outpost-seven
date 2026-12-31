"""Run real exact exported PCK at fixed simulation rates, not GPU benchmarks."""
import os,subprocess,sys,json,concurrent.futures,re,time
from pathlib import Path
p=Path(sys.argv[1]).resolve();out=Path(sys.argv[2]).resolve();out.mkdir(parents=True,exist_ok=True)
cases=[('easy',f,'test_stage17_easy_drive',[]) for f in (20,30,60,120)]+[
 ('full_day',60,None,['--qa-stage07','--qa-stage04','--qa-stage03']),('manual',60,'test_stage10_driver',[]),
 ('rider',60,'test_stage13_rider',[]),('camera',60,'test_stage12_chase_camera',[]),
 ('character',60,'test_stage15_character',[]),('contact',60,'test_stage16_contact',[]),('vehicle',60,'test_snowmobile',[])
]
def go(c):
 name,f,script,extra=c;key=f'{name}_{f}';d=out/key;d.mkdir(exist_ok=True);env=os.environ.copy()
 for k,v in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]:
  (d/v).mkdir(exist_ok=True);env[k]=str(d/v)
 args=['godot','--headless','--main-pack',str(p),'--fixed-fps',str(f)]
 if script:args+=['--script',f'res://tests/{script}.gd']
 args+=['--','--qa-stage17','--profile=0']+extra;t=time.monotonic()
 with (d/'qa.log').open('w') as log:
  try:r=subprocess.run(args,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=240);code=r.returncode
  except subprocess.TimeoutExpired:code=124;log.write('TIMEOUT\n')
 text=(d/'qa.log').read_text();rows=[x for x in text.splitlines() if re.search(r'\b[A-Z_0-9]+\s+\d+/\d+',x)][-4:]
 row={'case':key,'exit':code,'elapsed':time.monotonic()-t,'summaries':rows,'pass':code==0 and 'FAIL ' not in text and 'SCRIPT ERROR:' not in text}
 print(row,flush=True);return row
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as ex:rows=list(ex.map(go,cases))
Path('docs/stage17_exact_qa.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2))
if not all(x['pass'] for x in rows):sys.exit(1)
