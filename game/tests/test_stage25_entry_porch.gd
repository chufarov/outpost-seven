extends SceneTree
# Select through the real player's camera, operate the same action the mouse
# dispatches, and explicitly prove that an unrelated solid still occludes it.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("STAGE25_PORCH_FAIL "+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func action(g:Node,name:String,on:bool)->void:
	var e:=InputEventAction.new();e.action=name;e.pressed=on;g._input(e)
func aim(g:Node,p:Vector3,target:Vector3)->void:
	g.player.position=p;g.player.velocity=Vector3.ZERO;g.player.aim_at(target);await ticks(3)
	g.player.aim_at(target);await ticks(2);g.player.aim_at(target);g.selector.clear()
func direct(camera:Camera3D)->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_basis.z*3.,3)
	q.collide_with_areas=true
	return camera.get_world_3d().direct_space_state.intersect_ray(q)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await ticks(3)
	await g.qa_direct("stand","");g.player.eye.position=Vector3(0,1.54,0)
	var leaf:Node3D=g.cabin.objects.entry;var area:Area3D=g.cabin.targets.entry
	var outer:=leaf.get_node("OuterLever") as MeshInstance3D
	var inside:=leaf.find_child("Handle",true,false) as MeshInstance3D
	ck(outer.mesh==inside.mesh and outer.global_transform.basis.determinant()>0.,"original lever shared; correct triangle orientation")
	var zone:=area.get_node("PorchGripZone") as CollisionShape3D
	ck(zone.shape is SphereShape3D and area.get_meta("target_id")=="entry" and area.get_parent()==leaf,"one actionable ID, no solid on porch")
	var grip:Vector3=zone.global_position
	for p in [Vector3(4.85,0,.70),Vector3(4.75,0,.52),Vector3(4.70,0,1.05),Vector3(5.18,0,.97)]:
		await aim(g,p,grip)
		var hit:=direct(g.player.camera)
		print("CASE ",p," eye ",g.player.camera.global_position," tgt ",grip," actual ",zone.global_position," dir ",-g.player.camera.global_basis.z," hit ", hit.get("collider")," ray ",g.ray_target()," act ",g.activation_target())
		ck(hit.get("collider")==area,"closed: physical camera ray "+str(p))
		ck(g.ray_target()=="entry" and g.activation_target()=="entry","closed: selector and activation "+str(p))
		ck(g.door_grasp_point("entry").distance_to(grip)<.001,"closed: selected porch side "+str(p))
	var block:=StaticBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.08,1.5,1.1);shape.shape=box
	g.add_child(block);block.global_position=grip.lerp(g.player.camera.global_position,.5);block.add_child(shape)
	await ticks(3);g.selector.clear()
	ck(direct(g.player.camera).get("collider")==block and g.activation_target()!="entry","an independent opaque wall actually blocks use")
	block.queue_free();await ticks(3)
	await aim(g,Vector3(4.62,0,.87),grip)
	print("PREDRAG ",g.player.position," eye ",g.player.camera.global_position," grip ",grip," selected ",g.activation_target()," paused ",g.paused)
	action(g,"primary",true);await ticks(24)
	ck(g.drag_id=="entry" and g.drag_from_porch and not g.player.look_enabled,"mouse grab on porch side")
	for j in 3:
		var e:=InputEventMouseMotion.new();e.screen_relative=Vector2(7.,0.);g._input(e);await ticks(3)
		var pt:Vector3=g.door_grasp_point("entry")
		ck(zone.global_position.distance_to(pt)<.001,"selected contact follows moving leaf")
		var error_m:float=g.drag_grasp_world().distance_to(pt)
		print("PORCH_DRAG fraction=",g.door_amount("entry")," error_m=",error_m)
		ck(error_m<.045,"reachable actual bare-hand joint centre follows outer lever")
	ck(g.door_amount("entry")>.035 and g.drag_from_porch,"door physically moved; original side remains latched")
	action(g,"primary",false);await ticks(10)
	ck(g.drag_id=="" and g.player.look_enabled,"release restores control")
	g.player.position=Vector3(5.0,0,.85);g.set_door_amount("entry",.24);await ticks(2)
	await aim(g,leaf.to_global(Vector3(.72,0,.81)),zone.global_position)
	ck(direct(g.player.camera).get("collider")==area and g.activation_target()=="entry","moving porch zone still selectable at 24% opening")
	g.player.position=Vector3(5.05,0,.86);g.set_door_amount("entry",0.);await ticks(2)
	await aim(g,Vector3(3.55,0,.86),area.global_position)
	ck(g.activation_target()=="entry" and g.door_grasp_point("entry").distance_to(leaf.to_global(CabinWorld.ENTRY_INNER_GRASP))<.001,"old inside interaction uses inside lever")
	# From the other side this is a real E press, not a direct state edit.
	await aim(g,Vector3(4.62,0,.87),zone.global_position)
	action(g,"interact",true);await ticks(42)
	ck(g.state.entry_open and g.door_amount("entry")>.99,"E opens fully from porch")
	var q:=PhysicsRayQueryParameters3D.create(Vector3(4.5,1.3,.62),Vector3(3.84,1.3,.62),1)
	ck(g.cabin.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"full opening leaves passage free")
	# Equip through normal player actions. No visual-only glove is substituted.
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	ck(g.departure.gear.dressed(),"winter gear actually equipped")
	g.player.position=Vector3(5.05,0,.86);g.set_door_amount("entry",0.);await ticks(2)
	await aim(g,Vector3(4.62,0,.87),zone.global_position)
	action(g,"primary",true);await ticks(24)
	var winter_error:float=g.drag_grasp_world().distance_to(zone.global_position)
	print("PORCH_GLOVE error_m=",winter_error)
	ck(g.drag_id=="entry" and g.drag_from_porch and g.departure.gear_glove.visible and g.active_drag_rig()==g.departure.worn_pose.rig and winter_error<.045,"winter glove contacts same exterior handle")
	action(g,"cancel",true);await ticks(2)
	ck(g.drag_id=="" and g.player.look_enabled,"cancel releases winter hand")
	print("STAGE25_PORCH ",checks-failures,"/",checks)
	await g.shutdown(0 if failures==0 else 1)
