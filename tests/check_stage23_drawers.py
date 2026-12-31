"""Inspect exported drawer triangles: all six pockets, hollow tray, unchanged surroundings.
Run: python tests/check_stage23_drawers.py. Uses only Python's standard library.
"""
from collections import Counter
import json
from check_stage23_cabin import load, hit_height

XS = (.35, 1.02, 1.69, 2.36, 3.03, 3.70)
old, images = load('cabin_furniture_stage23')
fixed, fixed_images = load('cabin_furniture_stage23_storage')
tray, tray_images = load('stage23_kitchen_drawer')
assert fixed_images == images and len(images) == 3
assert len(tray_images) == 1 and tray_images.items() <= images.items()

def key(t):
    return tuple(sorted(tuple(round(a, 5) for a in v) for v in t))

# No non-kitchen triangles removed or modified; differences in shared pine or
# black steel must be inside one of the original carcasses, fronts or handles.
for name, tris in old.items():
    missing = Counter(map(key,tris)) - Counter(map(key,fixed[name]))
    if name not in {'Pine panels', 'Powder coated black'}:
        assert not missing and len(tris) == len(fixed[name]), name
    for tri in missing:
        assert any(all(abs(px-x) <= .3201 and .019 <= py <= .881
                       and -2.226 <= pz <= -1.548 for px,py,pz in tri) for x in XS), (name,tri)
assert abs(hit_height(fixed, 3.61, -1.93) - hit_height(old, 3.61, -1.93)) < 1e-5

def cuts(tris, coords, axis):
    # Ray along designated axis; remaining two projected coordinates in order.
    other = [i for i in range(3) if i != axis]
    k,l = other
    values = []
    for a,b,c in tris:
        ax,ay = a[k]-c[k],a[l]-c[l]; bx,by = b[k]-c[k],b[l]-c[l]
        qx,qy = coords[0]-c[k],coords[1]-c[l]
        det = ax*by-ay*bx
        if abs(det) < 1e-10: continue
        u,v = (qx*by-qy*bx)/det,(ax*qy-ay*qx)/det
        w = 1-u-v
        if min(u,v,w) >= -1e-7: values.append(round(a[axis]*u+b[axis]*v+c[axis]*w,4))
    return sorted(set(values))

wood = fixed['Pine panels']
# Each pocket is physically recessed, even the one directly below the sink.
# All of the open tray recedes into real clearance when closed.
for x in XS:
    for dx in (-.26,.018,.26):
        for h in (.54,.615,.674):
            assert max(cuts(wood, (x+dx,h),2)) == -2.038, (x,dx,h)
    assert max(cuts(wood,(x,.78),2)) == -1.615   # original fascia above pocket
    assert max(cuts(wood,(x+.300,.61),2)) == -1.615  # side stile
    assert max(cuts(old['Pine panels'],(x,.635),2)) == -1.585
# At its centre the moving tray really has thin wood at the bottom and air
# above. Across its centreline it has two sidewalls, with 520mm space between.
assert cuts(tray['Pine panels'],(.057,-.22),1) == [-.0745,-.0655]
assert cuts(tray['Pine panels'],(.01,-.22),0) == [-.273,-.26,.26,.273]
verts = [v for tris in tray.values() for tri in tris for v in tri]
bounds = [[round(min(v[i] for v in verts),4), round(max(v[i] for v in verts),4)] for i in range(3)]
assert bounds == [[-.3,.3],[-.105,.105],[-.3975,.051]], bounds
# Moving collider used by the game (relative to the facade) encloses the motion.
for a,b in zip(bounds,[[-.3,.3],[-.105,.105],[-.405,.055]]):
    assert a[0] >= b[0] and a[1] <= b[1]
print(json.dumps({'pockets_checked':len(XS),'rays_through_openings':len(XS)*9,
      'pocket_back_z_m':-2.038,'published_mesh_bounds_m':bounds,
      'stroke_m':.34,'original_texture_payloads_verified':len(images),
      'drawer_triangles':sum(map(len,tray.values()))},indent=2))
