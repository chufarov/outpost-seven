extends SceneTree
# Actual collision, actual door aim/hinge and rendered GLB surfaces in Main.
var n:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(value:bool,label:String)->void:
	n+=1
	if not value:
		failures+=1
		push_error("STAGE24_ENTRY_FAIL "+label)
func ray(space:PhysicsDirectSpaceState3D,y:float,z:float,mask:int)->Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(3.90,y,z),Vector3(4.32,y,z),mask))
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await physics_frame;await physics_frame
	var c:CabinWorld=g.cabin
	var frame:Node3D=c.get_node("stage24_entry_frame")
	var mesh:=c.find_mesh(frame);var target:Area3D=c.targets.entry
	var original:Node3D=c.objects.entry
	ck(target.get_parent()==original and target.get_meta("target_id")=="entry" and target.collision_layer==2,
		"original movable target only")
	ck(original.position.is_equal_approx(Vector3(4.10,0,.065)),"hinge origin")
	var materials:Array[String]=[]
	for i in mesh.mesh.get_surface_count():
		materials.append(mesh.get_active_material(i).resource_name)
	ck("Pine panels" in materials and "Charcoal vertical boards" in materials,"authentic cabin wood PBR surfaces")
	# Probe the triangles of the visual model on a QA-only layer. This body is
	# not part of gameplay (gameplay uses two small, cheap structural shapes).
	var visual:=StaticBody3D.new();visual.collision_layer=64;visual.collision_mask=0
	var shape:=CollisionShape3D.new();var triangles:=mesh.mesh.create_trimesh_shape()
	triangles.backface_collision=true;shape.shape=triangles;mesh.add_child(visual);visual.add_child(shape)
	await physics_frame;await physics_frame
	var space:=c.get_world_3d().direct_space_state
	for y in [2.092,2.14,2.248]:
		for z in [.10,.40,.73,1.05]:
			var hit:=ray(space,y,z,1)
			ck(not hit.is_empty() and hit.collider==frame.get_node("FixedHead"),"header physical "+str(Vector2(y,z)))
			ck(not ray(space,y,z,64).is_empty(),"header visible "+str(Vector2(y,z)))
	for y in [.08,.95,1.98]:
		var hit:=ray(space,y,1.112,1)
		ck(not hit.is_empty() and hit.collider==frame.get_node("FixedLatchJamb"),"side physical")
		ck(not ray(space,y,1.112,64).is_empty(),"side visible")
	# Even the 4 mm installation reveals do not expose the outdoors.
	for z in [.063,1.087]:
		ck(not ray(space,1.53,z,64).is_empty(),"rebate masks vertical reveal "+str(z))
	ck(not ray(space,2.083,.63,64).is_empty(),"rebate masks head reveal")
	ck(not ray(space,1.2,.65,1).is_empty(),"closed leaf blocks walk-through")
	g.state.bed=4;g.player.active=true;g.refresh()
	g.player.position=Vector3(3.55,0,.86);g.player.eye.position=Vector3(0,1.54,0)
	g.player.aim_at(target.global_position);await physics_frame;await physics_frame
	g.player.aim_at(target.global_position);g.selector.clear()
	ck(g.ray_target()=="entry" and g.activation_target()=="entry","in-game selection and activation at existing handle")
	g.player.position=Vector3(2.5,0,.84)
	for amount in [.20,.45,.75,1.]:
		ck(g.set_door_amount("entry",amount),"open leaf freely at "+str(amount));await physics_frame
	ck(absf(original.rotation.y+1.48)<.001 and g.state.entry_open,"unchanged inward swing")
	for x in [3.84,4.0,4.15,4.34,4.50]:
		ck(g.player.can_fit(OutpostPlayer.STAND_HEIGHT,Vector3(x,.015,.66)),"1.85 m player occupies passage x="+str(x))
	ck(ray(space,1.2,.65,1).is_empty() and ray(space,1.2,.65,64).is_empty(),"no collider or visual across opened doorway")
	g.player.position=Vector3(4.85,0,.65)
	ck(g.set_door_amount("entry",0.) and not g.state.entry_open,"can close again")
	print("STAGE24_ENTRY_FRAME ",n-failures,"/",n)
	await g.shutdown(0 if failures==0 else 1)
