"""Full Stage29 exact PCK regression + grounded scrub and shared resource QA."""
from pathlib import Path
import json, os, subprocess, sys
p,out=map(lambda x:Path(x).resolve(),sys.argv[1:3])
out.mkdir(parents=True,exist_ok=True)
subprocess.run([sys.executable,str(Path(__file__).with_name('run_stage29_qa.py')),str(p),str(out)],check=True)
d=out/'scrub30';d.mkdir(exist_ok=True)
env=os.environ.copy()
for key,name in [('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache'),('XDG_CONFIG_HOME','config')]:
 (d/name).mkdir(exist_ok=True);env[key]=str(d/name)
log=d/'qa.log'
args=['godot','--headless','--audio-driver','Dummy','--main-pack',str(p),'--fixed-fps','60','--script','res://tests/test_stage30_winter_scrub.gd','--','--profile=0']
with log.open('w') as stream:
 r=subprocess.run(args,env=env,stdout=stream,stderr=subprocess.STDOUT,timeout=240)
s=log.read_text()
summary=[x for x in s.splitlines() if x.startswith('STAGE30_QA ')]
okay=r.returncode==0 and summary==['STAGE30_QA 668/668'] and not any(x in s for x in ['SCRIPT ERROR:','Parse Error','STAGE30_FAIL','ObjectDB instances were leaked'])
print(summary)
(out/'stage30_result.json').write_text(json.dumps({'pass':okay,'summary':summary,'exit':r.returncode},indent=2))
if not okay:sys.exit(1)
