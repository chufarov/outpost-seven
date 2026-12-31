"""Use the official engine PCKPacker on validated Godot Windows-exported resources."""
from hashlib import sha256
from pathlib import Path
import json, os, subprocess, sys, tempfile
from make_pck_update import parse

BASE = "6e632ba007b7e12b405c236d45c6846652fe04150dceb110f239e957875dac3e"
NEW = {"tests/test_stage33_skyline.gdc","tests/test_stage33_skyline.gd.remap"}
CHANGED = {".godot/imported/alpine_backdrop.glb-0b3d2a2b8f33b2624fe07d62a18777c8.scn",
           "graphics/alpine_surface.gdshader"}
ROOT = Path(__file__).resolve().parents[1]
def digest(data): return sha256(data).hexdigest()
def main(old,fresh,out):
    a, ar = parse(old)
    b, br = parse(fresh)
    assert digest(a)==BASE
    aa = {n:a[o:o+s] for n,o,s,_ in ar}
    bb = {n:b[o:o+s] for n,o,s,_ in br}
    assert len(aa)==897 and not NEW.intersection(aa)
    assert all(aa[n]!=bb[n] for n in CHANGED)
    assert bb["graphics/alpine_surface.gdshader"]==(ROOT/"game/graphics/alpine_surface.gdshader").read_bytes()
    assert aa["assets/alpine_backdrop.glb.import"]==bb["assets/alpine_backdrop.glb.import"]
    contents = aa | {n:bb[n] for n in CHANGED|NEW}
    with tempfile.TemporaryDirectory(prefix="stage33-pack-",dir=out.parent) as directory:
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
    assert len(idx)==899
    info={"base_pck_sha256":BASE,"fresh_pck_sha256":digest(b),"candidate_pck_sha256":digest(final),
          "bytes":len(final),"entries":len(idx),"unchanged_entries":895,
          "replaced":{n:digest(bb[n]) for n in sorted(CHANGED)},
          "added":{n:digest(bb[n]) for n in sorted(NEW)},
          "removed":[]}
    out.with_suffix(".resources.json").write_text(json.dumps(info,indent=2)+"\n")
    print(json.dumps(info,indent=2))
if __name__=="__main__":
    main(*(Path(x).resolve() for x in sys.argv[1:4]))
