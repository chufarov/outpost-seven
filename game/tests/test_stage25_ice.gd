extends SceneTree
# Real Main scene and guard, actual water/ice surface arrays; not a renderer FPS test.
const Lake = preload("res://world/lake_opening_visual.gd")
var passed:=0
var count:=0
func ck(value:bool,label:String)->void:
	count+=1
	if value:passed+=1
	else:push_error("FAIL "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var r=g.rescue
	var w:MeshInstance3D=r.water_mesh;var m:=w.material_override as ShaderMaterial
	var rim:MeshInstance3D=r.scene.get_node("BrokenIceRim")
	var guard:StaticBody3D=r.scene.get_node("ThinIceGameplayBoundary")
	ck(w.global_position.distance_to(r.opening-Vector3.UP*.078)<.001 and rim.global_position.distance_to(w.global_position)<.001,"real opening coordinates")
	ck(w.mesh.get_surface_count()==1 and rim.mesh.get_surface_count()==1,"two effect surfaces only")
	var broad=g.cabin.find_mesh(g.cabin.get_node("lake_ice_preview"));var faces:PackedVector3Array=broad.mesh.get_faces()
	ck(faces.size()/3<150 and faces.size()/3>120,"original decorative quad tessellated only around aperture")
	var hits:=0
	var from:Vector3=broad.to_local(w.global_position)+Vector3.UP*2.
	for i in range(0,faces.size(),3):
		if Geometry3D.ray_intersects_triangle(from,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])!=null:hits+=1
	ck(hits==0,"no hidden rectangular ice underneath aperture")
	from+=Vector3.RIGHT*4.
	for i in range(0,faces.size(),3):
		if Geometry3D.ray_intersects_triangle(from,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])!=null:hits+=1
	ck(hits>=1,"broad ice retained next to aperture")
	var area:=0.
	for i in range(0,faces.size(),3):
		area+=(faces[i+1]-faces[i]).cross(faces[i+2]-faces[i]).length()*.5
	var rect=broad.mesh.get_aabb()
	ck(absf(rect.size.x-290.)<.003 and absf(rect.size.z-198.)<.003,"lake outer bounds retained")
	ck(area>290.*198.-12. and area<290.*198.-5.,"only local opening area removed")
	ck(broad.get_active_material(0)!=null,"original broad lake material retained")
	ck(w.mesh.get_faces().size()/3==63,"water fans")
	var arr:PackedVector3Array=rim.mesh.get_faces()
	ck(arr.size()/3<550 and arr.size()/3>400,"bounded local geometry")
	var hi:=-INF;var lo:=INF;var raised_chips:=0
	for v in arr:
		hi=maxf(hi,v.y);lo=minf(lo,v.y)
		if Vector2(v.x,v.z).length()<1.25 and v.y>.02:raised_chips+=1
	ck(hi>.065 and hi<.125 and lo<=.002,"exposed rim plus taper")
	ck(raised_chips>8,"floating chip tops")
	ck(m!=null and m.shader.resource_path.ends_with("lake_opening_water.gdshader"),"actual PBR water shader")
	ck(rim.material_override.vertex_color_use_as_albedo,"material uses ice face/dry shoulder colours")
	ck(is_equal_approx(guard.get_child(0).shape.radius,2.2) and is_equal_approx(guard.get_child(0).shape.height,4.),"original physical barrier")
	ck(guard.collision_layer==1 and guard.collision_mask==4,"original collision filtering")
	ck(Lake.contains_water(w,r.opening) and not Lake.contains_water(w,r.opening+Vector3.RIGHT*3.),"point in aperture")
	for i in [0,11,26,34,52]:
		var v:=Lake.point(i)
		ck(Lake.contains_water(w,w.to_global(v*.95)) and not Lake.contains_water(w,w.to_global(v*1.05)),"sector boundary "+str(i))
	var pt:Vector3=r.opening+Vector3(.32,.08,-.24)
	Lake.impact(w,pt)
	var orig:Vector2=m.get_shader_parameter("impact_origin")
	ck(orig.distance_to(Vector2(.32,-.24))<.001,"impact follows equipment position")
	ck(float(m.get_shader_parameter("impact_age"))<=.001,"impact starts at contact")
	Lake.impact(w,r.opening+Vector3.RIGHT*7.)
	ck(Vector2(m.get_shader_parameter("impact_origin")).distance_to(orig)<.001,"dry ice impact ignored")
	Lake.swimmer(w,pt,.75)
	ck(absf(float(m.get_shader_parameter("swimmer_strength"))-.75)<.001,"occupant wakes on water")
	Lake.swimmer(w,r.opening+Vector3.RIGHT*7.,1.)
	ck(absf(float(m.get_shader_parameter("swimmer_strength")))<.001,"wake silenced on shore")
	var quake:Tween=w.get_meta("impact_tween");quake.custom_step(2.2)
	ck(absf(float(m.get_shader_parameter("impact_age"))-2.)<.001,"transient ripple expires")
	print("STAGE25_ICE ",passed,"/",count," rim_triangles=",arr.size()/3," min_y=",lo," max_y=",hi)
	await g.shutdown(0 if passed==count else 1)
