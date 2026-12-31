import os,subprocess,resource,time,json,pathlib,sys
p=pathlib.Path(sys.argv[1]).resolve();out=pathlib.Path(sys.argv[2]).resolve();out.mkdir(parents=True,exist_ok=True)
u=out/'user';u.mkdir(exist_ok=True)
env=os.environ.copy();env.update(XDG_DATA_HOME=str(u/'data'),XDG_CONFIG_HOME=str(u/'config'),XDG_CACHE_HOME=str(u/'cache'))
t=time.monotonic();with_log=out/'run.log'
with with_log.open('wb') as f:r=subprocess.run(['godot','--headless','--fixed-fps','60','--main-pack',str(p),'--','--qa'],cwd=p.parent,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=65)
elapsed=time.monotonic()-t;log=with_log.read_text();line=next((x for x in log.splitlines() if 'OUTPOST_MORNING_QA' in x),'');result={'returncode':r.returncode,'scope':'Exported Windows PCK mounted in installed Linux Godot editor binary, headless diagnostic, not native Windows execution','elapsed_wall_seconds':elapsed,'peak_linux_rss_KiB':resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,'test_line':line,'script_error':'SCRIPT ERROR' in log,'exit_leak_warning':'ObjectDB instances were leaked' in log};(out/'result.json').write_text(json.dumps(result,indent=2));print(json.dumps(result));assert r.returncode==0 and '99/99' in line and not result['script_error'] and not result['exit_leak_warning']
