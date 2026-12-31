extends RefCounted
# Small local geometry on the actual lake. It never replaces collision or adds
# a simulation node per floe. Water + all ice require two opaque surfaces.
const WATER = preload("res://graphics/shaders/lake_opening_water.gdshader")
const LAKE_SURFACE = preload("res://graphics/shaders/lake_surface_25.gdshader")
const LAKE_MASKS = preload("res://graphics/textures/stage25_lake_masks.png")
const RADII := [.88,1.00,.97,1.10,.95,.94,1.07,1.00,.93,1.10,1.03,.96,.98,1.08,.91,.87,1.01,1.04,.94,1.08,.97]
const SECTORS := 63
const DEEP := Color("#31545f")
const SLAB := Color("#80a8b1")
const WET := Color("#728b94")
const RIME := Color("#b1c8cc")
const FRESH := Color("#ced9d8")
const FISSURE := Color("#50656e")

static func point(i:int)->Vector3:
	var seg:=float(i)*RADII.size()/SECTORS
	var j:=int(seg)
	var a:=TAU*float(i)/SECTORS
	var r:=lerpf(RADII[j%RADII.size()],RADII[(j+1)%RADII.size()],fmod(seg,1.))+.009*sin(a*22.+.6)
	return Vector3(1.77*r*cos(a),0,1.20*r*sin(a))

static func colored(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,c0:Color,c1:Color,c2:Color)->void:
	var normal:=(c-a).cross(b-a).normalized()
	if normal.length_squared()<.9:return
	for pair in [[a,c0],[b,c1],[c,c2]]:
		st.set_normal(normal);st.set_color(pair[1]);st.add_vertex(pair[0])

static func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,low:Color,high:Color)->void:
	colored(st,a,b,c,low,low,high)
	colored(st,a,c,d,low,high,high)

static func chip(st:SurfaceTool,p:Vector3,r:float,h:float,phase:float)->void:
	var base:Array[Vector3]=[];var top:Array[Vector3]=[]
	for i in 5:
		var a:=TAU*float(i)/5.+phase
		var b:=p+Vector3(cos(a)*r*(.8+.15*sin(i*3.)),.002,sin(a)*r*.60)
		base.append(b);top.append(b+Vector3(.007,h*(.78+.22*sin(a)),.005))
	for i in 5:
		var j:=(i+1)%5
		quad(st,base[j],base[i],top[i],top[j],DEEP,SLAB)
		colored(st,p+Vector3.UP*h,top[i],top[j],RIME.lightened(.05),SLAB,RIME)

# The old lake is a single 198 × 290 m decorative quad. Keep its exact extent,
# UV mapping and world position; the lake instance gets its own snow/ice finish. Only replace this instance's
# mesh by a connected ring with the local aperture. No edits to the source GLB,
# no shader discard across the lake and no collision/surface-height changes.
static func broad_ice(parent:Node3D,opening:Vector3)->MeshInstance3D:
	var host:=parent.get_parent()
	if not host:return null
	var root:=host.get_node_or_null("lake_ice_preview")
	if not root:return null
	var mesh:=root as MeshInstance3D
	if not mesh:
		var list:=root.find_children("*","MeshInstance3D",true,false)
		if list.size()!=1:return null
		mesh=list[0]
	if not mesh.mesh or mesh.mesh.get_surface_count()!=1:return null
	var arr:=mesh.mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_VERTEX].size()!=4 or arr[Mesh.ARRAY_TEX_UV]==null or arr[Mesh.ARRAY_TEX_UV].size()!=4:return null
	if not mesh.global_transform.basis.is_equal_approx(parent.global_transform.basis):return null
	var box:=mesh.mesh.get_aabb()
	var origin:=mesh.to_local(parent.to_global(opening))
	if box.size.y>.0002 or absf(origin.y-box.position.y)>.05:return null
	if origin.x-3.<box.position.x or origin.x+3.>box.end.x or origin.z-2.<box.position.z or origin.z+2.>box.end.z:return null
	return mesh

static func cut_ice(mesh:MeshInstance3D,base:Vector3,edge:Array[Vector3])->void:
	var old:=mesh.mesh;var box:=old.get_aabb();var arr:=old.surface_get_arrays(0)
	var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var uvs:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
	var uv0:=Vector2.ZERO;var uvx:=Vector2.RIGHT;var uvz:=Vector2.DOWN
	for i in points.size():
		if points[i].x<box.get_center().x and points[i].z<box.get_center().z:uv0=uvs[i]
		elif points[i].x>box.get_center().x and points[i].z<box.get_center().z:uvx=uvs[i]
		elif points[i].x<box.get_center().x and points[i].z>box.get_center().z:uvz=uvs[i]
	var patch:=SurfaceTool.new();patch.begin(Mesh.PRIMITIVE_TRIANGLES);patch.set_material(mesh.get_active_material(0))
	var rim:Array[Vector2]=[];var sorted:Array[Vector2]=[]
	for p in edge:
		var pos:=Vector2(p.x,p.z);rim.append(pos);sorted.append(pos)
	var lo:=Vector2(box.position.x-base.x,box.position.z-base.z)
	var hi:=Vector2(box.end.x-base.x,box.end.z-base.z)
	for corner in [lo,Vector2(hi.x,lo.y),hi,Vector2(lo.x,hi.y)]:
		for i in rim.size():
			var hit=Geometry2D.segment_intersects_segment(Vector2.ZERO,corner,rim[i],rim[(i+1)%rim.size()])
			if hit is Vector2:
				sorted.append(hit);break
	sorted.sort_custom(func(a:Vector2,b:Vector2)->bool:return a.angle()<b.angle())
	var far:Array[Vector2]=[]
	for v in sorted:
		var kx:=INF if absf(v.x)<.00001 else ((hi.x if v.x>0 else lo.x)/v.x)
		var ky:=INF if absf(v.y)<.00001 else ((hi.y if v.y>0 else lo.y)/v.y)
		far.append(v*minf(kx,ky))
	for i in sorted.size():
		var j:=(i+1)%sorted.size()
		for q in [sorted[j],sorted[i],far[i],sorted[j],far[i],far[j]]:
			var pos:=Vector3(q.x+base.x,box.position.y,q.y+base.z)
			patch.set_normal(Vector3.UP);patch.set_uv(uv0+(uvx-uv0)*((pos.x-box.position.x)/box.size.x)+(uvz-uv0)*((pos.z-box.position.z)/box.size.z));patch.add_vertex(pos)
	patch.index();patch.generate_tangents();mesh.mesh=patch.commit()

static func build(parent:Node3D,opening:Vector3)->MeshInstance3D:
	var broad:=broad_ice(parent,opening)
	# If the source lake mesh changes in a future version, keep the old
	# physically safe overlay rather than patching unknown geometry.
	var base:=opening+Vector3.DOWN*.078 if broad!=null else opening
	var edge_y:=.053 if broad!=null else -.019
	if broad!=null:edge_y=parent.to_local(broad.to_global(broad.mesh.get_aabb().position)).y-base.y
	var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ice:=SurfaceTool.new();ice.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner:Array[Vector3]=[];var lip:Array[Vector3]=[];var cap:Array[Vector3]=[];var edge:Array[Vector3]=[]
	for i in SECTORS:
		var a:=TAU*float(i)/SECTORS;var p:=point(i)
		var out:=Vector3(p.x*.67,0,p.z).normalized()
		var thick:=.037+.034*pow(.5+.5*sin(a*3.2+.65),2.)+.013*(.5+.5*sin(a*17.))
		var ledge:=.029+.065*(.5+.5*cos(a*5.2))+.029*pow(.5+.5*sin(a*13.),2.)
		var drift:=.028+.20*pow(.5+.5*sin(a*3.1-.6),3.)+.057*pow(.5+.5*cos(a*11.3),2.)
		inner.append(p);lip.append(p+out*.008+Vector3.UP*thick)
		cap.append(p+out*ledge+Vector3.UP*(thick+.003+.019*pow(.5+.5*cos(a*5.1),2.)))
		# The outer shoulder meets the cut lake sheet at the same elevation.
		edge.append(p+out*(ledge+drift)+Vector3.UP*edge_y)
	for i in SECTORS:
		var j:=(i+1)%SECTORS
		for p in [Vector3.ZERO,inner[i],inner[j]]:
			surface.set_color(Color(float(p!=Vector3.ZERO),0,0));surface.set_normal(Vector3.UP);surface.set_uv(Vector2(p.x,p.z));surface.add_vertex(p)
		var tone:=.5+.5*sin(i*1.4)
		quad(ice,inner[j],inner[i],lip[i],lip[j],DEEP.lerp(SLAB,.11*tone),SLAB.lerp(WET,.25*tone))
		quad(ice,lip[j],lip[i],cap[i],cap[j],SLAB.lerp(RIME,.18*tone),RIME.lerp(WET,.42*tone))
		var c:=smoothstep(.06,.24,cap[i].distance_to(edge[i]))
		quad(ice,cap[j],cap[i],edge[i],edge[j],WET.lerp(FRESH,c*.82),WET.lerp(RIME,c*.50))
	for i in [3,11,22,32,41,53]:
		var a:Vector3=edge[i];var radial:=Vector3(a.x,0,a.z).normalized();var side:=Vector3(-radial.z,0,radial.x)
		var b:=a+radial*(.16+.04*cos(i))+side*.075;var c:=b+radial*(.17+.08*sin(i))-side*.055
		a.y=edge_y+.001;b.y=edge_y+.003;c.y=edge_y+.002
		quad(ice,a-side*.009,a+side*.009,b+side*.004,b-side*.004,FISSURE,WET)
		colored(ice,b-side*.004,b+side*.004,c,FISSURE,WET,WET)
	chip(ice,Vector3(-1.06,0,.49),.17,.029,.3);chip(ice,Vector3(-.84,0,.60),.075,.013,.9)
	chip(ice,Vector3(.85,0,-.52),.14,.026,1.6);chip(ice,Vector3(.61,0,-.58),.059,.011,.1)
	chip(ice,Vector3(.93,0,.48),.093,.018,1.1)
	if broad!=null:
		var lake_box:=broad.mesh.get_aabb()
		var corner:=broad.to_global(lake_box.position);var opposite:=broad.to_global(lake_box.end)
		cut_ice(broad,broad.to_local(parent.to_global(base)),edge)
		var lake_mat:=ShaderMaterial.new();lake_mat.shader=LAKE_SURFACE
		lake_mat.set_shader_parameter("lake_masks",LAKE_MASKS)
		lake_mat.set_shader_parameter("powder_color",preload("res://assets/valley_ground_snow_albedo.png"))
		lake_mat.set_shader_parameter("grain_normal",preload("res://assets/valley_ground_snow_normal.png"))
		lake_mat.set_shader_parameter("lake_min",Vector2(minf(corner.x,opposite.x),minf(corner.z,opposite.z)))
		lake_mat.set_shader_parameter("lake_size",Vector2(absf(opposite.x-corner.x),absf(opposite.z-corner.z)))
		var world_opening:=parent.to_global(opening)
		lake_mat.set_shader_parameter("break_center",Vector2(world_opening.x,world_opening.z))
		broad.material_override=lake_mat
	var water:=MeshInstance3D.new();water.name="IrregularOpenWater";water.mesh=surface.commit()
	var mat:=ShaderMaterial.new();mat.shader=WATER;water.material_override=mat
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(water);water.position=base
	var rim:=MeshInstance3D.new();rim.name="BrokenIceRim";rim.mesh=ice.commit()
	var shell:=StandardMaterial3D.new();shell.vertex_color_use_as_albedo=true;shell.vertex_color_is_srgb=true
	shell.roughness=.54;shell.cull_mode=BaseMaterial3D.CULL_DISABLED;rim.material_override=shell
	parent.add_child(rim);rim.position=base
	return water

static func contains_water(water:MeshInstance3D,world_point:Vector3)->bool:
	var p:=water.to_local(world_point)
	var a:=fposmod(atan2(p.z/1.20,p.x/1.77),TAU)*SECTORS/TAU
	var i:=floori(a)%SECTORS;var l:=point(i);var r:=point((i+1)%SECTORS)
	return Vector2(r.x-l.x,r.z-l.z).cross(Vector2(p.x-l.x,p.z-l.z))>=-.00001

static func impact(water:MeshInstance3D,world_point:Vector3)->void:
	if not is_instance_valid(water) or not contains_water(water,world_point):return
	var p:=water.to_local(world_point);var mat:=water.material_override as ShaderMaterial
	mat.set_shader_parameter("impact_origin",Vector2(p.x,p.z));mat.set_shader_parameter("impact_age",0.)
	if water.has_meta("impact_tween"):
		var old:Tween=water.get_meta("impact_tween")
		if is_instance_valid(old):old.kill()
	var tw:=water.create_tween();water.set_meta("impact_tween",tw)
	tw.tween_property(mat,"shader_parameter/impact_age",2.,2.)

static func swimmer(water:MeshInstance3D,world_point:Vector3,amount:float)->void:
	if not is_instance_valid(water):return
	var p:=water.to_local(world_point);var mat:=water.material_override as ShaderMaterial
	mat.set_shader_parameter("swimmer_origin",Vector2(p.x,p.z))
	mat.set_shader_parameter("swimmer_strength",clampf(amount,0.,1.) if contains_water(water,world_point) else 0.)
