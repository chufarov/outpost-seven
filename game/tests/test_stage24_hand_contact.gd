extends SceneTree
# Real input activation, rendered hand asset's skinned pads vs the imported
# triangles of the furniture handle, including during physical object travel.
var checks:=0
var failures:=0
var pics:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL "+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func action(g:Node,name:String)->void:
	var e:=InputEventAction.new();e.action=name;e.pressed=true;g._input(e)
func shot(name:String)->void:
	if pics=="" or DisplayServer.get_name()=="headless":return
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	root.get_texture().get_image().save_png(pics.path_join(name+".png"))
func nearest_on_triangle(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->float:
	var ab:=b-a;var ac:=c-a;var ap:=p-a
	var normal:=ab.cross(ac)
	var d:=minf(p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,a,b)),
		minf(p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,b,c)),p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,c,a))))
	if normal.length_squared()<1e-19:return d
	var projection:=p-normal*(ap.dot(normal)/normal.length_squared())
	if (b-a).cross(projection-a).dot(normal)>=0. and (c-b).cross(projection-b).dot(normal)>=0. and (a-c).cross(projection-c).dot(normal)>=0.:
		d=minf(d,p.distance_squared_to(projection))
	return d
func actual_mesh_gap(part:Node3D,world:Vector3,material_fragment:String)->float:
	var mesh:MeshInstance3D=part.find_children("*","MeshInstance3D",true,false)[0]
	var p:=mesh.to_local(world);var d:=INF
	for i in mesh.mesh.get_surface_count():
		var mat:=mesh.mesh.surface_get_material(i)
		if mat==null or not mat.resource_name.to_lower().contains(material_fragment):continue
		var faces:=mesh.mesh.surface_get_arrays(i)
		var pos:PackedVector3Array=faces[Mesh.ARRAY_VERTEX];var idx:PackedInt32Array=faces[Mesh.ARRAY_INDEX]
		for k in range(0,idx.size(),3):
			d=minf(d,nearest_on_triangle(p,pos[idx[k]],pos[idx[k+1]],pos[idx[k+2]]))
	return sqrt(d)
func aim(g:Node,id:String,pos:Vector3)->void:
	g.player.position=pos;g.player.restore_stance(1.16,true)
	await ticks(3);g.player.aim_at(g.cabin.targets[id].global_position)
	await ticks(3);g.player.aim_at(g.cabin.targets[id].global_position);g.selector.clear()
	ck(g.ray_target()==id,"physical camera selection "+id)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage24-photos="):pics=arg.trim_prefix("--stage24-photos=");DirAccess.make_dir_recursive_absolute(pics)
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=true;g.state.house_light_on=true;g.refresh()
	var w:CabinHouseholdWorld=g.cabin.household_world
	for winter:bool in [false,true]:
		g.departure.gear.slots.glove_r="worn" if winter else "rack";g.refresh()
		var label:="winter" if winter else "bare"
		for id:String in ["fridge","drawer_0"]:
			g.household.fridge_open=false;g.household.fridge_fraction=0.;g.household.drawer_open.drawer_0=false;g.household.drawer_fraction.drawer_0=0.;w.update(g.household,g.player,true)
			await aim(g,id,Vector3(-.25,0,-.96) if id=="fridge" else Vector3(.34,0,-.84))
			var part:Node3D=w.fridge if id=="fridge" else w.drawers[id]
			var original:=part.global_transform;action(g,"interact")
			ck(g.household_reach.active(),"gesture starts "+label+id)
			await ticks(9);ck(part.global_transform.is_equal_approx(original) and not g.household_reach.contacted,"nothing moves before contact")
			await ticks(9);ck(g.household_reach.contacted and part.global_transform.is_equal_approx(original),"opposed fingers reached before furniture moves")
			await ticks(7)
			ck(not part.global_transform.is_equal_approx(original) and g.hand.visible and g.household_reach.last_fit,"hand follows moving furniture")
			var pose:HandPoseBlend=g.departure.worn_pose if winter else g.departure.bare_pose
			var gaps:=PackedFloat32Array();var ids:=PackedInt32Array()
			for finger:String in pose.surface.FINGERS:
				var tip:=pose.surface.fingertip_world(finger)
				gaps.append(actual_mesh_gap(part,tip,"satin pewter" if id=="fridge" else "powder coated"))
				ids.append(pose.surface.pads[finger].vertex)
			print("STAGE24_REAL_MESH ",label," ",id," vertex_ids=",ids," gaps_m=",gaps)
			ck(gaps[0]<.012 and gaps[1]<.012 and gaps[2]<.012 and gaps[3]<.012 and gaps[4]<.018,"five actual finger surfaces near actual hardware")
			var rig:=pose.rig;var a:=rig.get_bone_global_pose(pose.surface.upper).origin;var b:=rig.get_bone_global_pose(pose.surface.lower).origin;var c:=rig.get_bone_global_pose(pose.surface.palm).origin
			ck(absf(a.distance_to(b)-rig.get_bone_rest(pose.surface.lower).origin.length())<.001 and absf(b.distance_to(c)-rig.get_bone_rest(pose.surface.palm).origin.length())<.001,"arm length remains anatomical")
			await shot(label+"_"+id)
			if winter and id=="drawer_0":
				action(g,"cancel");await ticks(30)
				ck(not g.hand.visible and g.household.drawer_open.drawer_0,"cancel releases hand after furniture state committed")
			await g.wait_idle()
			ck(not g.household_reach.active() and not pose.surface.applied,"contact solver released")
	# Place player at the counter with the original authored meal already served.
	g.household.drawer_open.drawer_0=false;g.household.drawer_fraction.drawer_0=0.
	g.household.breakfast_ready=true;g.household.meal_count=0;w.update(g.household,g.player,true)
	await aim(g,"breakfast",Vector3(.51,0,-1.03))
	var meal:=w.breakfast_plate.find_child("Sandwich",true,false) as Node3D
	var dish:=w.breakfast_plate.find_child("Dish",true,false) as MeshInstance3D
	ck(meal!=null and dish!=null,"separate original food and dish")
	var initial:=meal.transform;var dish_origin:=dish.global_transform
	action(g,"interact");await ticks(10)
	var reach:HandPoseBlend=g.departure.worn_pose
	var elbow_y:=reach.rig.to_global(reach.rig.get_bone_global_pose(reach.surface.lower).origin).y
	ck(elbow_y>dish.global_position.y+.01,"forward reach routes elbow above counter")
	ck(meal.transform.is_equal_approx(initial) and g.household.meal_count==0,"food not lifted before reach")
	await ticks(28)
	ck(not meal.transform.is_equal_approx(initial) and dish.global_transform.is_equal_approx(dish_origin) and g.household.meal_count==0,"only sandwich lifts, plate and meal count stay")
	await shot("breakfast_lift")
	action(g,"cancel");await ticks(2)
	ck(meal.transform.is_equal_approx(initial) and g.household.breakfast_ready and g.household.meal_count==0,"cancel restores food, no false meal")
	g.player.aim_at(g.cabin.targets.breakfast.global_position);g.selector.clear();action(g,"interact")
	await ticks(48)
	ck(meal.global_position.distance_to(g.player.camera.global_position)<.38 and g.household.meal_count==0 and dish.global_transform.is_equal_approx(dish_origin),"bite reaches face with stationary dish")
	await shot("breakfast_bite");await g.wait_idle()
	ck(g.household.meal_count==1 and not g.household.breakfast_ready and w.empty_dish.visible,"one completed bite and dish remains")
	print("STAGE24_HAND_CONTACT ",checks-failures,"/",checks)
	await g.shutdown(0 if failures==0 else 1)
