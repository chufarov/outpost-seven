"""Correct the actual front-facing patch lettering found mirrored in visual QA.
Changes only the two artwork images/GLB URIs (same geometry, actions, rig)."""
from pathlib import Path
from PIL import Image,ImageOps
import hashlib,json,struct
P=Path(__file__).resolve().parents[1];T=P/'art_source/textures/stage15';A=P/'game/assets';C=A/'character15_textures';report=json.loads((P/'docs/stage15_texture_dedup.json').read_text());replacements={}
for name in ['patch_reed','patch_rescue']:
 src=T/(name+'.png');old=next(C.glob(name+'_*.png'));im=ImageOps.mirror(Image.open(src));im.save(src,optimize=True);data=src.read_bytes();sha=hashlib.sha256(data).hexdigest();new=C/(name+'_'+sha[:10]+'.png');new.write_bytes(data);replacements[old.name]=new.name
 for m in report['unique_images']:
  if m['file']==old.name:m['file']=new.name;m['sha256']=sha
 # Old imported paths will be rescanned; preserve all other textures. Only the two changed art files removed.
 old.unlink();imp=Path(str(old)+'.import')
 if imp.exists():imp.unlink()
for p in [A/'nathan_body_stage15.glb',A/'gear_parka_stage15.glb']:
 data=p.read_bytes();n=struct.unpack_from('<I',data,12)[0];js=data[20:20+n]
 for old,new in replacements.items():
  assert len(old)==len(new);js=js.replace(old.encode(),new.encode())
 p.write_bytes(data[:20]+js+data[20+n:])
report['unique_texture_bytes']=sum((C/m['file']).stat().st_size for m in report['unique_images']);(P/'docs/stage15_texture_dedup.json').write_text(json.dumps(report,indent=2));print(replacements)
