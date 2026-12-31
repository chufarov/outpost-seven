"""Export actual Blender mesh wire and UV data for technical verification."""
import bpy,json
from pathlib import Path
P=Path(__file__).resolve().parents[1]
out=P/'docs/captures06/technical';out.mkdir(parents=True,exist_ok=True)
data=[]
for o in bpy.data.objects:
 if o.type!='MESH' or o.name.startswith('Cut_'):continue
 if o.hide_render:continue
 # transform actual geometry, not an illustration
 v=[tuple(o.matrix_world@x.co) for x in o.data.vertices]
 uv=o.data.uv_layers.active
 e=[tuple(x.vertices) for x in o.data.edges]
 data.append({'name':o.name,'vertices':v,'edges':e,'uv_edges':[[(uv.data[p.loop_indices[i]].uv.x,uv.data[p.loop_indices[i]].uv.y),(uv.data[p.loop_indices[(i+1)%len(p.loop_indices)]].uv.x,uv.data[p.loop_indices[(i+1)%len(p.loop_indices)]].uv.y)] for p in o.data.polygons for i in range(len(p.loop_indices))] if uv else []})
(out/'topology.json').write_text(json.dumps(data))
print('mesh parts',len(data))
