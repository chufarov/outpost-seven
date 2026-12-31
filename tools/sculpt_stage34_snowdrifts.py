"""Author compact wind drifts in the original stitched near surface.

Run with the unchanged Stage33 terrain GLB and path to the source tree:
  python3 tools/sculpt_stage34_snowdrifts.py BASE.glb .
Only Y and corresponding smooth normals change. The same triangles provide
the render and physics meshes. The finish tapers to zero outside the clearing.
"""
from hashlib import sha256
import json
import math
from pathlib import Path
import struct
import sys

BASE_SHA = "1fb33c66fbfc0404834e493a3527e9c9faa7ff8ef992074985b84d282d9f3b8c"
STEP = 3
# x, z, downwind reach, crosswind reach, angle, metres, downwind asymmetry.
# Several overlapping lee shoulders, not a periodic noise texture or road lip.
DRIFTS = [
    (-14.0, 8.0, 12.0, 6.1, 24.0, .59, -.63),
    (-9.1, 13.5, 9.8, 5.4, 31.0, .49, -.58),
    # Short shallow swells break the continuous diagonal shadow-receiver ridge.
    (-5.8, 18.2, 10.4, 7.5, 20.0, .27, -.32),
    (0.9, 14.5, 7.8, 4.7, 23.0, .55, -.57),
    (2.8, 25.8, 10.7, 8.3, -12.0, .13, -.25),
    (-21.8, 0.5, 10.8, 5.4, 29.0, .43, -.47),
    (-17.1, -9.1, 10.4, 6.2, 32.0, .49, -.53),
    (22.5, 7.8, 9.4, 4.5, 34.0, .46, -.61),
    (29.0, 14.4, 11.8, 5.0, 26.0, .42, -.59),
]
MAX_HEIGHT = .54

def segment_distance(x, z, a, b):
    dx, dz = b[0] - a[0], b[2] - a[2]
    t = min(1.0, max(0.0, ((x - a[0]) * dx + (z - a[2]) * dz) / (dx*dx+dz*dz)))
    return math.hypot(x - (a[0]+dx*t), z - (a[2]+dz*t))

def smooth(lo, hi, value):
    t = max(0.0, min(1.0, (value-lo)/(hi-lo)))
    return t*t*(3.0-2.0*t)

def main(baseline, root):
    data = baseline.read_bytes()
    assert sha256(data).hexdigest() == BASE_SHA, 'Use exact original Stage33 terrain GLB'
    magic, version, size, jl, jt = struct.unpack_from('<4sIIII', data)
    assert (magic, version, size, jt) == (b'glTF', 2, len(data), 0x4e4f534a)
    doc = json.loads(data[20:20+jl])
    bl, bt = struct.unpack_from('<II', data, 20+jl)
    buf = bytearray(data[28+jl:])
    assert (bl, bt) == (len(buf), 0x004e4942)
    primitive, = doc['meshes'][0]['primitives']
    def layout(attr):
        acc = doc['accessors'][primitive['attributes'][attr]]
        view = doc['bufferViews'][acc['bufferView']]
        assert acc['componentType'] == 5126 and acc['type'] == 'VEC3' and not acc.get('byteOffset')
        return view['byteOffset'], acc['count'], acc
    po, count, pa = layout('POSITION')
    no, nc, _ = layout('NORMAL')
    assert count == nc == 1641
    route = json.loads((root/'game/data/valley_route.json').read_text())['points']
    segments = [(a,b) for a,b in zip(route,route[1:]) if min(a[2],b[2]) <= 57]
    trig = [(x,z,l,w,math.cos(math.radians(a)),math.sin(math.radians(a)),h,s)
            for x,z,l,w,a,h,s in DRIFTS]
    def relief(x,z):
        if not (-35 < x < 44 and -22 < z < 43):
            return 0.0
        # A cell's 4.243 m diagonal gives >6 m zero-deformation clearance
        # from the established route, even along a triangle interior.
        route_distance = min(segment_distance(x, z,a,b) for a,b in segments)
        gate = smooth(10.5, 13.0, route_distance)
        # Protect the building, porch, tread landing, and initial staging area.
        clearing = math.hypot(max(-8.5-x, x-9.0, 0.0), max(-5.5-z, z-8.0, 0.0))
        gate *= smooth(3.1, 6.5, clearing)
        if gate == 0.0:
            return 0.0
        h = 0.0
        for cx,cz,a,b,c,s,amp,skew in trig:
            dx,dz=x-cx,z-cz
            u,v=(dx*c+dz*s)/a,(-dx*s+dz*c)/b
            q = max(0.0,1.0-u*u-v*v)
            h += amp*q*q*q*(1.0+skew*u)
        # Smooth saturation preserves ridges without flat clipped tops.
        return MAX_HEIGHT*math.tanh(h/MAX_HEIGHT)*gate
    offsets,final_y = {}, []
    normal_changes = 0
    for i in range(count):
        x,y,z=struct.unpack_from('<fff',buf,po+12*i)
        mm=round(relief(x,z)*1000)
        if mm:
            assert x%STEP==z%STEP==0
            assert min(segment_distance(x,z,a,b) for a,b in segments)>10.5
            struct.pack_into('<f',buf,po+12*i+4,y+mm*.001)
            offsets[int(x),int(z)]=mm
        final_y.append(struct.unpack_from('<f',buf,po+12*i+4)[0])
        eps = .5
        dx=(relief(x+eps,z)-relief(x-eps,z))/(2*eps)
        dz=(relief(x,z+eps)-relief(x,z-eps))/(2*eps)
        if abs(dx)+abs(dz)>1e-9:
            nx,ny,nz=struct.unpack_from('<fff',buf,no+12*i)
            normal = (nx/max(ny,.01)-dx, 1.0, nz/max(ny,.01)-dz)
            d=math.sqrt(sum(v*v for v in normal))
            struct.pack_into('<fff',buf,no+12*i,*(v/d for v in normal))
            normal_changes+=1
    assert 70 < len(offsets) < 260
    pa['min'][1],pa['max'][1] = min(final_y),max(final_y)
    serialized = json.dumps(doc,separators=(',',':')).encode()
    serialized += b' '*(-len(serialized)%4)
    rebuilt=struct.pack('<4sIIII',b'glTF',2,28+len(serialized)+bl,len(serialized),jt)+serialized+struct.pack('<II',bl,bt)+buf
    (root/'game/assets/terrain_near_stage18.glb').write_bytes(rebuilt)
    xx,zz=zip(*offsets)
    x0,x1=min(xx)-STEP,max(xx)+STEP; z0,z1=min(zz)-STEP,max(zz)+STEP
    rows=[[offsets.get((x,z),0) for x in range(x0,x1+1,STEP)] for z in range(z0,z1+1,STEP)]
    (root/'game/data/stage34_snowdrifts.json').write_text(json.dumps(
        {"grid_step_m":STEP,"x0":x0,"z0":z0,"heights_mm":rows},
        separators=(',',':'))+'\n')
    print('changed vertices:',len(offsets),'normal changes:',normal_changes,'height mm max:',max(offsets.values()),
          'runtime grid:',x0,x1,z0,z1,'triangles unchanged: 3160')

if __name__=='__main__':
    main(Path(sys.argv[1]).resolve(),Path(sys.argv[2]).resolve())
