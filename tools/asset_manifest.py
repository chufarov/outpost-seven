import json,struct,csv,hashlib
from pathlib import Path
P=Path(__file__).resolve().parents[1]
with (P/'docs'/'asset_manifest.csv').open('w',newline='',encoding='utf-8-sig') as f:
 w=csv.writer(f);w.writerow(['id','path','source_blend','status','mesh_nodes','triangles','materials','embedded_images','file_bytes','sha256','license'])
 for p in sorted((P/'game/assets').glob('*.glb')):
  data=p.read_bytes();length=struct.unpack_from('<I',data,12)[0];g=json.loads(data[20:20+length]);tri=0
  for m in g.get('meshes',[]):
   for prim in m.get('primitives',[]):
    n=g['accessors'][prim.get('indices',prim['attributes']['POSITION'])]['count'];tri+=n//3 if prim.get('mode',4)==4 else 0
  exterior=p.stem.startswith(('spruce_detail','spruce_far','terrain_distant','nr700'))
  source='OutpostSeven_WinterScrub_Stage30.blend' if p.stem=='stage30_winter_scrub' else 'OutpostSeven_EveningJournal_Stage07.blend' if p.stem=='evening_journal' else 'OutpostSeven_Stage07_Footprint.blend' if p.stem=='stage07_footprint' else 'OutpostSeven_Stage07_Interactions.blend' if p.stem in ('stage07_switch','stage07_dash_snow') else 'OutpostSeven_RescueRightHand_Stage06.blend' if p.stem=='winter_right_view' else 'OutpostSeven_NightLighting_Stage05.blend' if p.stem in ('gear_headlamp','bedside_lamp') else 'OutpostSeven_Nathan_Anatomy.blend' if p.stem=='nathan_body' else 'OutpostSeven_Nathan_InteractionHand.blend' if p.stem=='hand_right' else 'OutpostSeven_Nathan_Gloves.blend' if p.stem.startswith('gear_glove_') else 'OutpostSeven_ValleySkyline_33.blend' if p.stem=='alpine_backdrop' else 'OutpostSeven_Lighting_Stage04.blend' if p.stem=='warm_pendant' else 'OutpostSeven_ForestLOD_Stage04.blend' if p.stem.startswith('spruce_') and p.stem.endswith('_natural') else 'OutpostSeven_Nathan_Body.blend' if p.stem=='nathan_body' else 'OutpostSeven_Gear_Stage02.blend' if p.stem.startswith('gear_') else 'OutpostSeven_Valley_Stage02.blend' if p.stem.startswith(('valley_','terrain_near','lake_ice','blue_marker','ski_stamp','track_stamp')) else 'OutpostSeven_Exterior_Study.blend' if exterior else 'OutpostSeven_Stage01.blend'
  status='stationary study, no driving' if p.stem=='nr700_stationary' else 'prototype model in current game (not final photorealism)'
  w.writerow([p.stem,str(p.relative_to(P)),source,status,sum('mesh' in x for x in g.get('nodes',[])),tri,len(g.get('materials',[])),len(g.get('images',[])),len(data),hashlib.sha256(data).hexdigest(),'MakeHuman CC0 anatomical geometry/diffuse (license in art_source/third_party/makehuman); adapted original apparel' if p.stem in ('nathan_body','hand_right','gear_glove_0','gear_glove_1') else 'Original tailored pattern geometry; Poly Haven CC0 photography maps' if p.stem=='winter_right_view' else 'original project geometry and procedural materials'])
with (P/'docs'/'reference_sha256.txt').open('w',encoding='utf-8') as f:
 for p in sorted((P/'references').iterdir()):
  if p.is_file():f.write(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name+'\n')
