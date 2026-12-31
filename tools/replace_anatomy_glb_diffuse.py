"""Deterministic GLB image substitution, retains geometry, skins, UV and existing materials.
Use if slow headless Blender export is blocked; Blender source regeneration is in adapt_nathan_makehuman.py.
"""
import json,struct
from pathlib import Path
P=Path(__file__).resolve().parents[1];tex=(P/'art_source/textures/nathan_makehuman_diffuse_2k.jpg').read_bytes()
for stem in ('nathan_body','hand_right'):
 path=P/'game/assets'/f'{stem}.glb';b=path.read_bytes();assert b[:4]==b'glTF';length,tag=struct.unpack_from('<II',b,12);assert tag==0x4e4f534a;d=json.loads(b[20:20+length]);blen,btag=struct.unpack_from('<II',b,20+length);assert btag==0x004e4942;bin_=b[28+length:28+length+blen]
 image=next((x for x in d['images'] if x['name']=='nathan_skin_albedo'),None)
 if image is None:
  assert any(x['name']=='nathan_makehuman_diffuse_2k' for x in d['images']);continue
 view=d['bufferViews'][image['bufferView']];idx=view['byteOffset'];size=view['byteLength'];end=idx+(size+3)//4*4;padded=tex+b'\0'*((-len(tex))%4);delta=len(padded)-(end-idx)
 assert all(v is view or not(idx<=v.get('byteOffset',0)<end) for v in d['bufferViews']);bin_=bin_[:idx]+padded+bin_[end:]
 for v in d['bufferViews']:
  if v is not view and v.get('byteOffset',0)>=end:v['byteOffset']+=delta
 view['byteLength']=len(tex);image['name']='nathan_makehuman_diffuse_2k';image['mimeType']='image/jpeg';d['buffers'][0]['byteLength']+=delta
 raw=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode();raw+=b' '*((-len(raw))%4);total=28+len(raw)+len(bin_);out=struct.pack('<4sII',b'glTF',2,total)+struct.pack('<II',len(raw),0x4e4f534a)+raw+struct.pack('<II',len(bin_),0x004e4942)+bin_
 tmp=path.with_suffix('.tmp');tmp.write_bytes(out);tmp.replace(path);print('PATCHED',path,len(out))
