extends SceneTree
# Standalone integration with actual Main/cabin collision geometry. Setup skips
# morning story; checks free placement/dynamics/identity, not the morning route.
const Free=preload("res://interactions/free_item_placement.gd")
func _initialize()->void:
	call_deferred("run")
func settle(frames:int)->void:
	for i in range(frames):await physics_frame
func aim(g,p:Vector3,target:Vector3)->void:
	g.player.position=p;g.player.velocity=Vector3.ZERO;g.player.eye.position=Vector3(0,1.73,0);g.player.aim_at(target)
	await settle(4)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.state.bed=4;g.player.active=false;g.player.qa_no_camera_effects=true;g.alarm_sound.stop()
	var module:FreeItemPlacement
	if "free_items" in g and g.free_items!=null:module=g.free_items
	else:module=Free.new();module.setup(g)
	var visual=g.cabin.objects.mug
	var original_id:int=visual.get_instance_id()
	g.state.held="mug";g.state.slots.mug="hand";g.refresh()
	await aim(g,Vector3(2.85,0,-.55),Vector3(3.0,.98,-1.80))
	g.check(module.resolve("place","")=="free_place","real counter ray admits stable arbitrary placement")
	module.rotate(2.)
	var p:Dictionary=module.probe("mug")
	g.check(not p.is_empty(),"rotated mug remains valid near counter center")
	g.check(module.commit("free_place",""),"placement commit")
	g.refresh();module.refresh();await settle(3)
	g.check(g.state.slots.mug=="surface" and g.state.held=="","single identity surface slot")
	g.check(absf(visual.global_position.y-.992)<.025,"authored countertop height respected")
	g.check(absf(visual.rotation.y-PI/6.)<.05,"rotation retained")
	var persisted:Dictionary=module.snapshot();var old:Dictionary=g.state.snapshot()
	g.check(persisted.items.has("mug"),"saved movable item record")
	var original_pos:Vector3=visual.global_position
	await aim(g,Vector3(2.85,0,-.55),g.cabin.targets.mug.global_position)
	g.check(g.ray_target()=="mug","placed item retains real ray pickup target")
	g.refresh();module.refresh()
	g.check(visual.get_instance_id()==original_id and visual.global_position.distance_to(original_pos)<.01,"refresh never creates duplicate")
	g.state.held="jug";g.state.slots.jug="hand";g.refresh();module.refresh()
	await aim(g,Vector3(2.85,0,-.55),original_pos+Vector3.UP*.05)
	g.check(module.probe("jug").is_empty(),"occupied mug footprint rejected")
	await aim(g,Vector3(2.85,0,-.55),Vector3(3.0,1.1,-2.36))
	g.check(module.probe("jug").is_empty(),"vertical wall rejected")
	# Retrieve same object, then physically drop into clear open space.
	g.state.held="mug";g.state.slots.mug="hand";g.state.slots.jug="counter";g.refresh();module.refresh()
	g.check(not module.proxies.has("mug"),"pickup frees proxy")
	await aim(g,Vector3(.0,0,.15),Vector3(.1,.45,.95))
	g.check(module.commit("free_drop",""),"swept drop in clear interior")
	g.refresh();module.refresh()
	var start:Vector3=visual.global_position
	for i in range(150):
		await physics_frame
		module.tick(1./60.)
	g.check(g.state.slots.mug=="floor" and visual.global_position.y<start.y-.3,"rigid body dropped with gravity")
	g.check(visual.global_position.y>-.025 and visual.global_position.y<.20,"floor collision prevents falling through")
	g.check(visual.get_instance_id()==original_id,"drop keeps visual identity")
	var drop_pos:Vector3=visual.global_position
	var drop_data:Dictionary=module.snapshot()
	g.check(module.restore(drop_data),"restore free body state")
	g.refresh();module.refresh();await settle(2)
	g.check(visual.global_position.distance_to(drop_pos)<.08,"persisted position restored")
	var bad:Dictionary=drop_data.duplicate(true);bad.items.mug.rotation=[INF,0,0]
	g.check(not module.restore(bad),"invalid saved rotation rejected")
	await aim(g,Vector3(.0,0,.15),g.cabin.targets.mug.global_position)
	g.check(g.ray_target()=="mug","dropped item visible to real interaction ray")
	if "free_items" in g and g.free_items!=null:
		g.check(g.perform("interact","mug"),"real pickup transaction accepted");await g.wait_idle()
	else:g.state.held="mug";g.state.slots.mug="hand";g.refresh();module.refresh()
	g.check(not module.proxies.has("mug") and visual.get_instance_id()==original_id,"retrieval removes physical proxy once")
	print("OUTPOST_FREE_ITEMS_FIXTURE ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
