"""Lossless runtime GLB image externalization + exact SHA-256 deduplication (geometry, rig, animations unchanged).
Also packs the authored garment AO and roughness into one conventional ORM map with no metallic. Sources remain in Blender and third_party.
Run only after Blender exports. Runtime glb + texture directory are an inseparable asset set.
"""
import json,struct,hashlib,re, pathlib,io, shutil
from PIL import Image
import numpy as np
P=pathlib.Path(__file__).resolve().parents[1];A=P/'game/assets';C=A/'character15_textures';C.mkdir(exist_ok=True);T=P/'art_source/textures/stage15';S=P/'art_source/third_party/character15'
files=[A/x for x in ['nathan_body_stage15.glb','hand_right_stage15.glb','winter_right_view_stage15.glb','gear_parka_stage15.glb','gear_boot_stage15_0.glb','gear_boot_stage15_1.glb','gear_trousers_stage15.glb']]
cache={};uses={};stats=[]
def store(name,data,mime):
 h=hashlib.sha256(data).hexdigest(); ext='.jpg' if mime=='image/jpeg' else '.png';clean=re.sub(r'[^A-Za-z0-9_-]+','_',pathlib.Path(name).stem).strip('_') or 'image'
 if h not in cache:
  path=C/(clean+'_'+h[:10]+ext);path.write_bytes(data);cache[h]=path.name;uses[h]=[]
 return 'character15_textures/'+cache[h],h

def orm(prefix):
 folder=S/'clothes'/('male_casualsuit05' if prefix=='winter' else 'male_casualsuit02');src=folder/(folder.name+'_ao.png');ao=Image.open(src).convert('L').resize((1024,1024),Image.Resampling.LANCZOS);base=np.asarray(Image.open(T/(prefix+'_albedo.jpg')).convert('RGB').resize((1024,1024))).astype(float)
 rough=np.clip((.78 if prefix=='winter' else .86)+.08*(base.mean(2)-70)/100,.58,.94)
 if prefix=='winter':rough[(base[:,:,0]>base[:,:,2]*1.45)&(base[:,:,0]>90)]=.70;rough[(base.max(2)-base.min(2)<25)&(base.mean(2)>85)]=.52
 im=Image.fromarray(np.stack([np.asarray(ao),np.uint8(rough*255),np.zeros_like(ao,dtype=np.uint8)],axis=2));p=T/(prefix+'_orm.png');im.save(p,optimize=True);return p.read_bytes()
orms={k:orm(k) for k in ['winter','home']}
for p in files:
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];doc=json.loads(b[20:20+n]);data=b[28+n:];views=doc['bufferViews'];images=doc.get('images',[]);image_views=set();img_bytes=0
 # Convert all exact embedded images to shared resource paths.
 for img in images:
  if 'bufferView' not in img:raise RuntimeError('Expected fresh Blender export '+str(p))
  idx=img.pop('bufferView');view=views[idx];raw=data[view.get('byteOffset',0):view.get('byteOffset',0)+view['byteLength']];img_bytes+=len(raw);image_views.add(idx);uri,h=store(img.get('name','image'),raw,img.pop('mimeType','image/png'));img['uri']=uri;uses[h].append(p.name+':'+img.get('name','image'))
 # PBR packed occlusion+roughness for real fitted materials. Add shared image/texture and patch glTF standard fields.
 for mat in doc.get('materials',[]):
  name=mat.get('name','')
  prefix='winter' if name=='Winter garment' else 'home' if name=='Home garment' else None
  if prefix:
   uri,h=store(prefix+'_orm.png',orms[prefix],'image/png');uses[h].append(p.name+':'+prefix+'_orm');idx=len(images);images.append({'name':prefix+'_orm','uri':uri});ti=len(doc.setdefault('textures',[]));doc['textures'].append({'source':idx});mr=mat.setdefault('pbrMetallicRoughness',{});mr['roughnessFactor']=1;mr['metallicFactor']=0;mr['metallicRoughnessTexture']={'index':ti};mat['occlusionTexture']={'index':ti,'strength':.69}
 # Preserve exact vertex, index, weights and animation accessor bytes, changing only offsets.
 buf=bytearray();new_views=[];mapping={}
 for i,v in enumerate(views):
  if i in image_views:continue
  off=v.get('byteOffset',0);raw=data[off:off+v['byteLength']];mapping[i]=len(new_views);nv=dict(v);nv['byteOffset']=len(buf);new_views.append(nv);buf.extend(raw);buf.extend(b'\0'*(-len(buf)%4))
 for ac in doc['accessors']:
  if 'bufferView'in ac:ac['bufferView']=mapping[ac['bufferView']]
  if 'sparse'in ac:
   for k in ['indices','values']:ac['sparse'][k]['bufferView']=mapping[ac['sparse'][k]['bufferView']]
 doc['bufferViews']=new_views;doc['buffers'][0]['byteLength']=len(buf);js=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);out=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf;p.write_bytes(out)
 stats.append({'asset':p.name,'source_bytes':len(b),'runtime_glb_bytes':len(out),'embedded_image_bytes':img_bytes,'images':len(images),'accessors':len(doc['accessors'])})
report={'assets':stats,'texture_count':len(cache),'original_embedded_references':sum(x['images'] for x in stats),'unique_texture_bytes':sum((C/n).stat().st_size for n in cache.values()),'unique_images':[{'sha256':h,'file':cache[h],'uses':uses[h]} for h in cache]}
(P/'docs/stage15_texture_dedup.json').write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items() if k!='unique_images'},indent=2))
