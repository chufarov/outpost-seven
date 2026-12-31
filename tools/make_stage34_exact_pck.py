"""Use the official engine PCKPacker on validated Godot Windows-exported resources."""
from hashlib import sha256
from pathlib import Path
import json, os, subprocess, sys, tempfile
from make_pck_update import parse

BASE = "9bf3e23c9134bc9a80a58bea1fca2a737eb6c35e612690b15a3957bb6d379a58"
NEW = {"data/stage34_snowdrifts.json","tests/test_stage34_snowdrifts.gdc","tests/test_stage34_snowdrifts.gd.remap"}
CHANGED = {".godot/imported/terrain_near_stage18.glb-24c18806a395823f6d410f724e0e05bf.scn",
           "world/surface_service.gdc", "world/cabin_world.gdc",
           "data/save_service.gdc","missions/day_01/day_01.gdc"}
ROOT = Path(__file__).resolve().parents[1]
def digest(data): return sha256(data).hexdigest()
def main(old,fresh,out):
    a, ar = parse(old)
    b, br = parse(fresh)
    assert digest(a)==BASE
    aa = {n:a[o:o+s] for n,o,s,_ in ar}
    bb = {n:b[o:o+s] for n,o,s,_ in br}
    assert len(aa)==899 and not NEW.intersection(aa)
    assert all(aa[n]!=bb[n] for n in CHANGED)
    assert bb["data/stage34_snowdrifts.json"]==(ROOT/"game/data/stage34_snowdrifts.json").read_bytes()
    assert aa["assets/terrain_near_stage18.glb.import"]==bb["assets/terrain_near_stage18.glb.import"]
    contents = aa | {n:bb[n] for n in CHANGED|NEW}
    with tempfile.TemporaryDirectory(prefix="stage34-pack-",dir=out.parent) as directory:
        root=Path(directory); files=[]
        for i,(name,data) in enumerate(sorted(contents.items())):
            p=root/str(i);p.write_bytes(data);files.append({"path":name,"source":str(p)})
        manifest=root/"resources.json"
        manifest.write_text(json.dumps(files,separators=(",",":")))
        env=os.environ | {f"XDG_{k}_HOME":str(root/k.lower()) for k in ("DATA","CONFIG","CACHE")}
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(ROOT/"game"),
                     "--script",str(ROOT/"tools/pack_stage31_selected_resources.gd"),"--",
                     "--manifest="+str(manifest),"--output="+str(out)],check=True,env=env,timeout=120)
    final, idx=parse(out)
    assert len(idx)==len(contents)
    assert all(final[o:o+s]==contents[n] for n,o,s,_ in idx)
    assert len(idx)==902
    info={"base_pck_sha256":BASE,"fresh_pck_sha256":digest(b),"candidate_pck_sha256":digest(final),
          "bytes":len(final),"entries":len(idx),"unchanged_entries":894,
          "replaced":{n:digest(bb[n]) for n in sorted(CHANGED)},
          "added":{n:digest(bb[n]) for n in sorted(NEW)},
          "removed":[]}
    out.with_suffix(".resources.json").write_text(json.dumps(info,indent=2)+"\n")
    print(json.dumps(info,indent=2))
if __name__=="__main__":
    main(*(Path(x).resolve() for x in sys.argv[1:4]))
