"""After fresh Blender export, relink equal cabin color maps without touching BIN/accessors.
Preserve embedded source bytes for reversible editing. Does not remove any PNG/GLB.
Usage: python tools/share_cabin_textures28.py [project root]
"""
import hashlib, json, struct, sys
from pathlib import Path
TARGETS = {
    "cabin_furniture_stage23_storage": ("pine", "floor", "cloth"),
    "entry_door": ("darkwood", "pine"), "cupboard_door": ("pine",),
    "map": ("pine",), "stage23_kitchen_drawer": ("pine",)
}
CANON = {**{k: f"cabin_shell_{k}.png" for k in ("pine", "floor", "darkwood")}, "cloth":"blanket_cloth.png"}

def patch(root):
    a=root/"game"/"assets"
    prepared=[]
    for stem,names in TARGETS.items():
        path=a/(stem+".glb")
        b=path.read_bytes()
        header=struct.unpack_from("<4sII",b)
        jslen,jstype=struct.unpack_from("<I4s",b,12)
        bin_chunk=b[20+jslen:]
        assert header==(b"glTF",2,len(b)) and jstype==b"JSON" and bin_chunk[4:8]==b"BIN\0" and struct.unpack_from("<I",bin_chunk)[0]==len(bin_chunk)-8, path
        doc=json.loads(b[20:20+jslen]);data=bin_chunk[8:]
        assert {im["name"] for im in doc["images"]}==set(names)
        changes=0
        for im in doc["images"]:
            name=im["name"];canonical=CANON[name];uri=im.get("uri")
            assert (a/canonical).read_bytes()==(a/(stem+"_"+name+".png")).read_bytes(), (path,name)
            if uri is not None:
                assert uri==canonical and "bufferView" not in im,(path,uri,canonical)
                continue
            assert im["mimeType"]=="image/png"
            v=doc["bufferViews"][im["bufferView"]];off=v.get("byteOffset",0)
            assert v["buffer"]==0 and data[off:off+v["byteLength"]]==(a/canonical).read_bytes(),(path,name)
            params=lambda path:path.read_text().split("[params]",1)[1]
            assert params(a/(canonical+".import"))==params(a/(stem+"_"+name+".png.import")),name
            del im["mimeType"],im["bufferView"];im["uri"]=canonical;changes+=1
        if not changes:continue
        js=json.dumps(doc,separators=(",",":"),ensure_ascii=False).encode()
        js+=b" "*(-len(js)%4)
        candidate=struct.pack("<4sIII4s",b"glTF",2,20+len(js)+len(bin_chunk),len(js),b"JSON")+js+bin_chunk
        # The complete original BIN including embedded pixels, geometry, animations, offsets, etc. must be identical.
        assert candidate[20+len(js):]==bin_chunk
        original=json.loads(b[20:20+jslen])
        assert all(doc[key]==value for key,value in original.items() if key!="images")
        print(stem, "links",changes,"unchanged_bin_sha256",hashlib.sha256(bin_chunk).hexdigest())
        prepared.append((path,candidate))
    for path,b in prepared:path.write_bytes(b)

if __name__=="__main__":
    patch(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1])
