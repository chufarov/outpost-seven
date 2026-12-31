"""Verify actual paired captures + ABBA telemetry, build unretouched visual sheets."""
from collections import defaultdict
from pathlib import Path
import json,sys
from PIL import Image, ImageDraw, ImageFont
import numpy as np

def analyze(root, docs):
    raw=defaultdict(list)
    matrices={}
    target=docs/"stage33"
    target.mkdir(exist_ok=True)
    for line in (root/"bench.log").read_text().splitlines():
        if line.startswith("STAGE33_ABBA "):
            _,key,mode,block,payload=line.split(" ",4)
            raw[key].append({"mode":mode,"block":int(block),**json.loads(payload)})
    assert len(raw)==4 and all([x["mode"] for x in rs]==["A","B","B","A"] for rs in raw.values())
    stats={}
    for n, r in raw.items():
        a=(r[0]["p50_ms"]+r[3]["p50_ms"])*.5
        b=(r[1]["p50_ms"]+r[2]["p50_ms"])*.5
        assert len({x["draws_p50"] for x in r})==1 and len({x["primitives_p50"] for x in r})==1
        stats[n]={"baseline_mean_p50_ms":round(a,4),"candidate_mean_p50_ms":round(b,4),
                  "delta_percent":round((b/a-1)*100,3),"draws":r[0]["draws_p50"],
                  "primitives":r[0]["primitives_p50"],"blocks":r}
        assert b/a<=1.1, (n,a,b)
    for m in ("before","after"):
        for line in (root/f"render-{m}.log").read_text().splitlines():
            if line.startswith("STAGE33_CAPTURE "):
                _,_,key,properties=line.split(" ",3)
                matrices.setdefault(key,{})[m]=properties
    assert len(matrices)==8
    changes={}
    for name,m in matrices.items():
        assert m["before"]==m["after"], (name,m)
        a,b=(np.asarray(Image.open(root/"frames"/f"{tag}_{name}.png").convert("RGB")).astype("int16")
             for tag in ("before","after"))
        assert a.shape==b.shape==(540,960,3)
        delta=np.max(np.abs(a-b),axis=2)
        assert int((delta>=5).sum())>1500
        changes[name]={"different_pixels":int((delta>0).sum()),
                       "difference_ge_5_pixels":int((delta>=5).sum()),
                       "bottom_140_different_pixels":int((delta[400:]>0).sum())}
    details={"renderer":"Godot 4.8 Compatibility / Mesa llvmpipe LP2 / Xorg / 960x540",
             "benchmark":"same-process ABBA, 6 warm-up and 12 measured frames per block; arithmetic mean of two medians",
             "performance":stats,"captures":changes,"matched_camera_draw_counters":matrices,
             "native_windows_tested":False,"intel_hd_520_tested":False,"vulkan_tested":False}
    (target/"visual_metrics.json").write_text(json.dumps(details,ensure_ascii=False,indent=2)+"\n")
    return details

def compare(root,target,name):
    w,h=960,540
    a,b=[Image.open(root/"frames"/f"{side}_{name}.png").convert("RGB") for side in ("before","after")]
    out=Image.new("RGB",(2*w+12,h+54),(15,22,30))
    out.paste(a,(0,54));out.paste(b,(w+12,54))
    canvas=ImageDraw.Draw(out)
    font=ImageFont.truetype("DejaVuSans.ttf",24)
    for x,label in [(18,"0.32 · до"),(w+30,"0.33 · после")]:
        canvas.text((x,15),label,font=font,fill=(235,243,250))
    out.save(target,quality=92,subsampling=0,optimize=True)

if __name__=="__main__":
    root, docs, packages=(Path(x).resolve() for x in sys.argv[1:4])
    info=analyze(root, docs)
    for key,label in [("cabin_p4_q0","Cabin"),("road760_p4_q0","Road"),("lake_p4_q0","Lake")]:
        compare(root, packages/f"Stage33_{label}_Before_After.jpg", key)
    for name,r in info["performance"].items():
        print(name,r["baseline_mean_p50_ms"],r["candidate_mean_p50_ms"],r["delta_percent"])
    print(json.dumps(info["captures"],ensure_ascii=False))
