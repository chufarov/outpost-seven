"""Preserve original Blender export, split it into stationary dish and movable food.
No new triangles or changed vertex attributes. Keeps loose crumbs on the dish.
"""
import json, struct
from pathlib import Path
from copy import deepcopy
assets=Path(__file__).resolve().parents[1]/"game/assets"
b=(assets/"stage23_breakfast.glb").read_bytes()
jlen=struct.unpack_from("<I",b,12)[0];j=json.loads(b[20:20+jlen])
raw=bytearray(b[28+jlen:]); groups=[[],[]]
def view(a):
    v=j["bufferViews"][a["bufferView"]]
    return v.get("byteOffset",0)+a.get("byteOffset",0),v
for prim in j["meshes"][0]["primitives"]:
    name=j["materials"][prim["material"]]["name"]
    dest=0 if name.startswith(("Breakfast stoneware","Hand-painted rim")) else 1
    if not name.startswith("Rye crumb |"):
        groups[dest].append(prim);continue
    ai=j["accessors"][prim["indices"]];av=j["accessors"][prim["attributes"]["POSITION"]]
    io,_=view(ai);vo,vv=view(av);stride=vv.get("byteStride",12)
    fmt={5121:"B",5123:"H",5125:"I"}[ai["componentType"]]
    src=struct.unpack_from("<"+fmt*ai["count"],raw,io)
    indices=[[],[]]
    for i in range(0,len(src),3):
        triangle=src[i:i+3]
        # All original loose crumbs sit on the glazed dish, well below the
        # top crumb surface of the sandwich. The split is by complete triangle.
        y=[struct.unpack_from("<f",raw,vo+v*stride+4)[0] for v in triangle]
        assert max(y)<.014 or min(y)>.020
        indices[int(min(y)>.020)].extend(triangle)
    assert sum(map(len,indices))==len(src) and all(indices)
    for k,values in enumerate(indices):
        raw.extend(bytes((-len(raw))%4));new=struct.pack("<"+fmt*len(values),*values)
        bi=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":len(raw),"byteLength":len(new),"target":34963});raw.extend(new)
        a=deepcopy(ai);a.update(bufferView=bi,byteOffset=0,count=len(values),min=[min(values)],max=[max(values)])
        p=deepcopy(prim);p["indices"]=len(j["accessors"]);j["accessors"].append(a);groups[k].append(p)
j["meshes"]=[{"name":n,"primitives":s} for n,s in zip(("Dish","Sandwich"),groups)]
j["nodes"]=[{"name":"Stage24Breakfast","children":[1,2]},{"name":"Dish","mesh":0},{"name":"Sandwich","mesh":1}]
j["scenes"]=[{"nodes":[0]}];j["scene"]=0;j["buffers"][0]["byteLength"]=len(raw)
js=json.dumps(j,separators=(",",":")).encode();js+=b" "*((-len(js))%4);raw.extend(bytes((-len(raw))%4))
out=struct.pack("<4sII",b"glTF",2,28+len(js)+len(raw))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(raw),b"BIN\0")+raw
(assets/"stage24_breakfast.glb").write_bytes(out)
