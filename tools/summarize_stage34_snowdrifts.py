"""Summarize exact paired Godot OpenGL captures, raw A/B/B/A, unchanged boundaries."""
from collections import defaultdict
from hashlib import sha256
import json
from pathlib import Path
import re
import struct
import sys

from PIL import Image, ImageDraw, ImageFont
import numpy as np

def mesh(p):
    d = p.read_bytes()
    n = struct.unpack_from("<I", d, 12)[0]
    g = json.loads(d[20:20+n])
    bin_ = d[28+n:]
    q = g["meshes"][0]["primitives"][0]
    def parse(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        return bin_[v["byteOffset"]:v["byteOffset"]+v["byteLength"]]
    return {k:parse(i) for k,i in q["attributes"].items()} | {"indices":parse(q["indices"])}

def geometry(base,new):
    a,b = mesh(base),mesh(new)
    for key in ["indices","TEXCOORD_0"]:
        assert a[key]==b[key], key
    va=np.frombuffer(a["POSITION"],dtype="<f4").reshape(-1,3)
    vb=np.frombuffer(b["POSITION"],dtype="<f4").reshape(-1,3)
    assert va.shape==vb.shape==(1641,3)
    assert np.array_equal(va[:,[0,2]],vb[:,[0,2]])
    rim=np.max(abs(va[:,[0,2]]),axis=1)>=57
    normals_a=np.frombuffer(a["NORMAL"],dtype="<f4").reshape(-1,3)
    normals_b=np.frombuffer(b["NORMAL"],dtype="<f4").reshape(-1,3)
    assert np.array_equal(va[rim],vb[rim]) and np.array_equal(normals_a[rim],normals_b[rim])
    lift=vb[:,1]-va[:,1]
    assert min(lift)==0. and 0.4<max(lift)<.55 and np.count_nonzero(lift)==102
    return {"surfaces":1,"vertices":len(lift),"triangles":len(a["indices"])//6,"updated_heights":102,
            "unchanged_rim_vertices":int(np.count_nonzero(rim)),"changed_normals":int(np.count_nonzero(np.any(normals_a!=normals_b,axis=1))),
            "max_lift_m":float(max(lift)),"identical_index_uv_xz":True,"initial_sha256":sha256(base.read_bytes()).hexdigest(),
            "final_sha256":sha256(new.read_bytes()).hexdigest()}

def capture_proof(path):
    ans={}
    for line in path.read_text().splitlines():
        match=re.fullmatch(r"STAGE34_CAPTURE [AB] (\S+) cam=(.+) draws=([\d.]+) primitives=([\d.]+)",line)
        if match:
            name,cam,draws,prim=match.groups()
            ans[name]={"camera":cam,"draws":int(float(draws)),"primitives":int(float(prim))}
    assert len(ans)==8
    return ans

def timing(path):
    raw=defaultdict(list)
    for line in path.read_text().splitlines():
        if line.startswith("STAGE34_ABBA "):
            _,name,phase,j,data=line.split(" ",4)
            raw[name].append({"phase":phase,"block":int(j)}|json.loads(data))
    assert len(raw)==4
    answer={}
    for name,blocks in raw.items():
        assert [b["phase"] for b in blocks]==list("ABBA") and len({b["draws_p50"] for b in blocks})==1
        assert len({b["primitives_p50"] for b in blocks})==1
        a=float(np.mean([b["p50_ms"] for b in blocks if b["phase"]=="A"]))
        b=float(np.mean([b["p50_ms"] for b in blocks if b["phase"]=="B"]))
        pct=(b/a-1)*100
        answer[name]={"base_p50_ms":a,"new_p50_ms":b,"change_percent":pct,"limit_pass":pct<=10,"blocks":blocks}
    return answer

def paired(a,b):
    font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",20)
    canvas=Image.new("RGB",(960,1152),(13,20,28));drawing=ImageDraw.Draw(canvas)
    for y,label,pic in [(0,"0.33 · ДО",a),(576,"0.34 · ПОСЛЕ",b)]:
        drawing.text((20,y+5),label,font=font,fill=(236,246,253))
        canvas.paste(pic,(0,y+36))
    return canvas

def main(captures,base,new,output):
    output.mkdir(parents=True,exist_ok=True)
    aa=capture_proof(captures/"reference.log")
    bb=capture_proof(captures/"candidate.log")
    assert aa==bb,"camera and render counters must agree"
    results={}
    for name in sorted(aa):
        a=Image.open(captures/"reference"/f"A_{name}.png").convert("RGB")
        b=Image.open(captures/"candidate"/f"B_{name}.png").convert("RGB")
        assert a.size==b.size==(960,540)
        da=np.asarray(a,dtype=np.int16);db=np.asarray(b,dtype=np.int16)
        d=abs(da-db).max(axis=2)
        results[name]=aa[name]|{"pixel_change_any":int(np.count_nonzero(d)),
                       "pixel_change_gte5":int(np.count_nonzero(d>=5)),
                       "first_changed_row":int(np.nonzero(d>=5)[0].min()) if np.any(d>=5) else None}
        if name.startswith("roadfar_"):assert not np.any(d),name
        if name.startswith("lake_") and np.any(d):
            # The unchanged open water uses shader TIME. Its 86 × 5 pixel
            # screen rectangle can vary independently between application runs.
            yy,xx=np.nonzero(d)
            assert yy.min()>=337 and yy.max()<=341 and xx.min()>=387 and xx.max()<=472, name
            results[name]["animated_water_bounds_px"]=[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]
            results[name]["max_water_rgb_delta"]=int(d.max())
        if name in {"cabin_p4_q0","sw_p5_q0","drift_p5_q0"}:
            pair=paired(a,b)
            pair.save(output/f'{name}_before_after.jpg',quality=91,subsampling=0,optimize=True)
    d={"geometry":geometry(base,new),"matched_captures":results,"same_process_software_gl_abba":timing(captures/"abba.log"),
       "resolution":[960,540],"native_windows_or_gpu_evidence":False}
    (output/"visual_metrics.json").write_text(json.dumps(d,indent=2)+"\n")
    print(json.dumps(d,indent=2))
    if not all(t["limit_pass"] for t in d["same_process_software_gl_abba"].values()):
        sys.exit("Stage34 performance gate did not pass; retain .33.")

if __name__=="__main__":
    main(*(Path(x).resolve() for x in sys.argv[1:5]))
