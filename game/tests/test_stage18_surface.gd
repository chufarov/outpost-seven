extends SceneTree
# Regression test on instantiated Main, not an isolated math stand-in.
var checked:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checked+=1
	if not ok:
		failed+=1;push_error("FAIL "+label)
func ground_at(cabin:CabinWorld,x:float,z:float)->Dictionary:
	var y:=cabin.surface.height_at(x,z)
	var query:=PhysicsRayQueryParameters3D.create(Vector3(x,y+.35,z),Vector3(x,y-.8,z),1)
	return cabin.get_world_3d().direct_space_state.intersect_ray(query)
func scan(root:Node,result:Array[MeshInstance3D])->void:
	if root is MeshInstance3D:result.append(root)
	for c in root.get_children():
		if not c is StaticBody3D:scan(c,result)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var cabin:CabinWorld=g.cabin
	await physics_frame
	check(cabin.get_node_or_null("valley_road")==null,"no floating overlapping road ribbon")
	var meshes:Array[MeshInstance3D]=[]
	scan(cabin.get_node("terrain_near_stage18"),meshes);scan(cabin.get_node("valley_ground_stage18"),meshes)
	var mat:ShaderMaterial=meshes[0].material_override
	check(mat!=null and mat.shader.resource_path in ["res://graphics/world_snow.gdshader","res://graphics/world_snow_economy.gdshader"],"near terrain uses dedicated world snow shader")
	for mesh in meshes:
		var m:=mesh.material_override as ShaderMaterial;var same:=m!=null and m in cabin.land_snow_materials and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if same:
			for tag in ["route_distance","route_origin","route_size","snow_color","macro_map","rock_map"]:
				same=same and m.get_shader_parameter(tag)==mat.get_shader_parameter(tag)
		check(same,"common world-coordinate material and shadow contract "+str(mesh.name))
	var max_gap:=0.
	# Raycast each 4 m boundary span between close and valley mesh, including
	# points where their former 3 m / 4 m grids intersected.
	for sign_side in [-1.,1.]:
		for t in range(-58,59,2):
			for axis in [0,1]:
				var inner:float=sign_side*59.995
				var outer:float=sign_side*60.005
				var a:=ground_at(cabin,inner,t) if axis==0 else ground_at(cabin,t,inner)
				var b:=ground_at(cabin,outer,t) if axis==0 else ground_at(cabin,t,outer)
				if a.is_empty() or b.is_empty():
					check(false,"boundary collision coverage "+str([axis,sign_side,t]))
					continue
				var gap:=absf(float(a.position.y)-float(b.position.y))
				max_gap=maxf(max_gap,gap)
				check(gap<.012,"boundary height continuity "+str([axis,sign_side,t,gap]))
	var max_route_error:=0.
	for p in cabin.surface.route:
		var hit:=ground_at(cabin,p.x,p.z)
		if hit.is_empty():
			check(false,"missing collision on canonical route "+str(p))
			continue
		var error:=absf(hit.position.y-p.y);max_route_error=maxf(max_route_error,error)
		check(error<.22,"route ray stays at physical ground "+str([p,error]))
	var img:=load("res://graphics/textures/stage18_route_distance.png").get_image() as Image
	var max_mask_distance:=0.
	for p in cabin.surface.route:
		var uv:=(Vector2(p.x,p.z)-Vector2(-160,-24))/.5
		var d:=img.get_pixel(floori(uv.x),floori(uv.y)).r*16.
		max_mask_distance=maxf(max_mask_distance,d)
		check(d<.6,"route mask centered at canonical route "+str(p))
	var max_offroute_error:=0.
	check(cabin.surface.sculpt_features.size()==13,"all authored landforms loaded")
	for f in cabin.surface.sculpt_features:
		var x:float=f[0];var z:float=f[1]
		var q:=ground_at(cabin,x,z)
		check(not q.is_empty(),"authored feature physical collision")
		if not q.is_empty():
			var error:=absf(q.position.y-cabin.surface.height_at(x,z));max_offroute_error=maxf(max_offroute_error,error)
			check(error<.18,"authored feature matches analytic placement "+str([x,z,error]))
	for p in cabin.surface.route:
		check(cabin.surface.landform_height(p.x,p.z,0.)==0.,"authored feature never changes route center")
	print("STAGE18_LANDFORMS offroute_error_m=",max_offroute_error)
	print("STAGE18_SURFACE ",checked-failed,"/",checked," gap_m=",max_gap," route_error_m=",max_route_error," mask_error_m=",max_mask_distance," shared_meshes=",meshes.size())
	await g.shutdown(failed)
