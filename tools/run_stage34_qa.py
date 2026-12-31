"""Test the actual game with isolated saves, both source and exact export."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

def run(source, pack, output):
    output.mkdir(parents=True, exist_ok=True)
    source = Path(source).resolve()
    pack = Path(pack).resolve()
    actual_godot = shutil.which("godot")
    assert actual_godot
    wrapper_dir = output / "source-command"
    wrapper_dir.mkdir(exist_ok=True)
    wrapper = wrapper_dir / "godot"
    wrapper.write_text("""#!/usr/bin/env python3
import os,sys
args=sys.argv[1:]
if '--main-pack' in args:
    i=args.index('--main-pack')
    args[i:i+2]=['--path',os.environ['STAGE33_SOURCE']]
godot=os.environ['STAGE33_GODOT']
os.execv(godot,[godot,*args])
""")
    wrapper.chmod(0o700)
    evidence = {}
    for mode in ("source","exact"):
        here = output/mode
        here.mkdir(exist_ok=True)
        env = os.environ.copy()
        env.update(QA_WORKERS=env.get("QA_WORKERS","2"))
        if mode=="source":
            env.update(PATH=str(wrapper_dir)+os.pathsep+env["PATH"],
                       STAGE33_SOURCE=str(source),STAGE33_GODOT=actual_godot)
        with (here/"canonical.log").open("w") as log:
            subprocess.run([sys.executable,str(ROOT/"tools/run_stage30_qa.py"),str(pack),str(here)],
                           env=env,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=480)
        reg = json.loads((here/"results.json").read_text())
        assert len(reg)==65 and all(r["pass"] for r in reg)
        extras = {k:json.loads((here/f"{k}_result.json").read_text())
                  for k in ("stage29","stage29_autosave","stage30")}
        assert all(v["pass"] for v in extras.values())
        for key in ("DATA","CONFIG","CACHE"):
            folder = here/key.lower()
            folder.mkdir(exist_ok=True)
            env[f"XDG_{key}_HOME"]=str(folder)
        custom = here/"skyline33.log"
        with custom.open("w") as log:
            subprocess.run(["godot","--headless","--audio-driver","Dummy","--main-pack",str(pack),
                            "--fixed-fps","60","--script","res://tests/test_stage33_skyline.gd",
                            "--","--qa-stage22","--profile=0"],
                           env=env,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=80)
        report = custom.read_text()
        assert all(n not in report for n in ("SCRIPT ERROR","STAGE33_FAIL","Parse Error"))
        r=[x for x in report.splitlines() if x.startswith("STAGE33_SKYLINE 48/48 ")]
        assert len(r)==1
        snow = here/"snowdrifts34.log"
        with snow.open("w") as log:
            subprocess.run(["godot","--headless","--audio-driver","Dummy","--main-pack",str(pack),
                            "--fixed-fps","60","--script","res://tests/test_stage34_snowdrifts.gd",
                            "--","--qa-stage22","--profile=0"],
                           env=env,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=80)
        terrain = snow.read_text()
        assert all(n not in terrain for n in ("SCRIPT ERROR","STAGE34_FAIL","Parse Error"))
        n=[x for x in terrain.splitlines() if x.startswith("STAGE34_RELIEF 571/571 ")]
        assert len(n)==1
        evidence[mode]={"canonical_pass":len(reg),"extra_pass":len(extras),"new_pass":2,
                        "canonical":reg,"extra":extras,"skyline":r[0],"snowdrifts":n[0]}
        (output/"regression_summary.json").write_text(json.dumps(evidence,ensure_ascii=False,indent=2)+"\n")
        print(mode,f"{len(reg)+len(extras)+2}/70",r[0],n[0],flush=True)
if __name__=="__main__":
    run(*(Path(x).resolve() for x in sys.argv[1:4]))
