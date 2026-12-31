"""Asset regression: probe the real GLB triangles rather than accepting a flat black sink.
Run with system Python, before importing. Requires no third-party packages."""
import hashlib
import json
import math
from pathlib import Path
import struct

ASSETS=Path(__file__).resolve().parents[1]/'game'/'assets'


def load(stem):
    data=(ASSETS/(stem+'.glb')).read_bytes()
    size=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+size])
    raw=memoryview(data)[28+size:]
    assert len(doc['nodes'])==1 and doc['nodes'][0]['mesh']==0
    off=doc['nodes'][0].get('translation',(0.,0.,0.))
    def buf(i):
        v=doc['bufferViews'][i]
        return raw[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
    def accessor(i):
        a=doc['accessors'][i]
        fmt={'VEC3':'3','SCALAR':''}[a['type']]+{5126:'f',5123:'H',5125:'I'}[a['componentType']]
        return list(struct.iter_unpack('<'+fmt,buf(a['bufferView'])))
    materials={}
    for p in doc['meshes'][0]['primitives']:
        positions=[tuple(v[i]+off[i] for i in range(3)) for v in accessor(p['attributes']['POSITION'])]
        ix=[i[0] for i in accessor(p['indices'])]
        materials[doc['materials'][p['material']]['name']]=[tuple(positions[i] for i in ix[j:j+3]) for j in range(0,len(ix),3)]
    imgs={}
    for im in doc.get('images',[]):
        payload=buf(im['bufferView']) if 'bufferView' in im else (ASSETS/im['uri']).read_bytes()
        imgs[im['name']]=hashlib.sha256(payload).hexdigest()
    return materials,imgs


def hit_height(mats,x,z):
    heights=[]
    for tris in mats.values():
        for (ax,ay,az),(bx,by,bz),(cx,cy,cz) in tris:
            det=(bz-cz)*(ax-cx)+(cx-bx)*(az-cz)
            if abs(det)<1e-10:continue
            u=((bz-cz)*(x-cx)+(cx-bx)*(z-cz))/det
            v=((cz-az)*(x-cx)+(ax-cx)*(z-cz))/det
            w=1-u-v
            if min(u,v,w)<-1e-7:continue
            y=u*ay+v*by+w*cy
            if .80<y<1.10:heights.append(y)
    return max(heights)


if __name__=='__main__':
    old,old_images=load('cabin_furniture')
    new,new_images=load('cabin_furniture_stage23')
    rack,_=load('stage23_drying_rack')
    assert old_images==new_images and len(old_images)==3, 'Original textures changed'
    # Existing spout/target world coordinates. No intact wood layer inside the well.
    pout=hit_height(old,3.61,-1.93)
    pn=hit_height(new,3.61,-1.93)
    assert 1.0<pout<1.02 and .820<pn<.831
    assert .82<hit_height(new,3.68,-1.91)<.84
    for x in (3.35,3.85):
        assert math.isclose(hit_height(new,x,-1.91),hit_height(old,x,-1.91),abs_tol=.0001)
    pp=[p for tris in rack.values() for tri in tris for p in tri]
    assert abs(min(p[1] for p in pp))<1e-6 # feet are on the top, not floating
    wr=(3.02+min(p[0] for p in pp),3.02+max(p[0] for p in pp))
    assert 2.65<wr[0]<wr[1]<3.38 # jug left, basin right
    print(json.dumps({'old_surface_m':round(pout,4),'new_drain_m':round(pn,4),
      'unchanged_texture_count':len(old_images),'rack_world_x_range_m':[round(v,3) for v in wr],
      'triangles':{n:sum(len(tris) for tris in m.values()) for n,m in
                   [('previous_furniture',old),('new_furniture',new),('drying_rack',rack)]}},indent=2))
