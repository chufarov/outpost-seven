extends SceneTree
## Run after real full-day QA in the same isolated XDG data directory. This
## checks actual completion saves from .28 and .29, not forced mission flags.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	if "--verify-stage29-checkpoints" in OS.get_cmdline_user_args():
		var pre:Dictionary=OutpostSave.load_data("user://outpost7_ready_qa.json")
		var lake:Dictionary=OutpostSave.load_data("user://outpost7_lake_qa.json")
		g.check(not pre.is_empty() and not pre.departure.gear.arrived and not pre.departure.gear.returned,"predeparture evidence immutable after full route")
		g.check(not lake.is_empty() and lake.departure.gear.arrived and not lake.departure.gear.returned and lake.rescue.stage==0,"lake arrival evidence immutable after rescue and return")
	g.save_path="user://outpost7_return_qa.json";g.restore_game();await physics_frame
	var gear:OutpostEquipment=g.departure.gear
	var original_evening:Dictionary=g.evening.snapshot()
	var original_events:Array=g.state.events.duplicate()
	var original_route:Array=gear.route_events.duplicate()
	g.check(g.evening.complete and g.rescue.can_return() and gear.returned and original_evening.stored.size()==8,"loaded actually completed day checkpoint")
	if not g.evening.complete:await g.shutdown(1);return
	g.check(g.resolve("place","mount").begins_with("!"),"still cannot ride without winter gear")
	for id in OutpostEquipment.WEAR:
		g.check(g.cabin.targets[id].collision_layer==2,"completed gear is accessible: "+id)
		await g.qa_at(id,"interact","gear_pick")
		if gear.held!=id:continue
		g.check(g.cabin.objects[id].get_parent()==g.hold,"real item held: "+id)
		await g.qa_direct("primary","");await g.qa_direct("interact","")
		g.check(gear.slots[id]=="worn" and gear.secured.get(id,false),"re-equipped and secured: "+id)
	g.check(gear.dressed(),"winter outfit completely re-equipped")
	g.check(g.evening.snapshot()==original_evening,"journal and completion history unchanged")
	g.check(g.resolve("interact",g.evening.JOURNAL_ID).contains("Запись сохранена"),"written journal remains readable with outfit worn")
	# Store rescue bag at home. No active incident exists, so it is optional.
	await g.qa_at("strap_left","primary","gear_unstrap_left")
	g.check(g.resolve("place","mount").begins_with("!"),"unsecured load still blocks ride")
	await g.qa_at("strap_right","primary","gear_unstrap_right")
	await g.qa_at("bag","interact","gear_pick")
	await g.qa_at("gear_bench","place","gear_return")
	g.check(gear.slots.bag=="rack" and not gear.ready_to_ride() and gear.ready_to_drive_free(),"bag stored and optional after completed chapter")
	g.check(g.resolve("place","mount")=="gear_mount" and g.departure.hint("mount").contains("Сесть"),"free trip mount available with consistent hint")
	g.save_path="user://stage29_home_free.json";g.save_game();g.restore_game();await physics_frame
	gear=g.departure.gear
	g.check(g.evening.snapshot()==original_evening and gear.dressed() and gear.slots.bag=="rack","save/load post-chapter outfit and cargo")
	g.check(g.resolve("radio","").contains("Новых вызовов нет"),"on-foot radio does not revive mission")
	await g.qa_at("mount","place","gear_mount")
	g.check(g.departure.riding and g.objective_text().contains("Свободная поездка"),"actual post-chapter mount enters free driving")
	g.send_action("vehicle_engine");await create_timer(.8).timeout
	g.check(g.cabin.sled.engine_on,"normal engine control works after completion")
	g.send_action("forward");g.send_action("forward",false)
	if g.cabin.sled.parking:g.send_action("stand")
	var route:Dictionary=await g.qa_drive_to(44.,4200)
	g.check(route.ok and float(route.progress)>42. and float(route.distance)>20.,"actual physical free ride on previously travelled road")
	print("STAGE29_FREE_ROUTE ",JSON.stringify(route))
	g.send_action("vehicle_radio")
	g.check(g.notice.text.contains("Новых вызовов нет"),"mounted radio acknowledges end of duty")
	var saved_sled:Vector3=g.cabin.sled.global_position
	g.save_path="user://stage29_riding_free.json";g.save_game();g.restore_game();await physics_frame
	gear=g.departure.gear
	# Older saves intentionally restore a parked sled and the player safely
	# beside it, never a moving physics body. Preserve that existing contract.
	g.check(not g.departure.riding and g.player.active and gear.slots.bag=="rack" and g.evening.complete,"save/load free ride restores safe parked state")
	g.check(g.cabin.sled.global_position.distance_to(saved_sled)<.3 and g.player.global_position.distance_to(saved_sled)<2. and g.cabin.sled.parking and not g.cabin.sled.engine_on and g.player.camera.current,"saved location retained with parked sled and walking camera")
	await g.qa_at("mount","place","gear_mount")
	g.departure.qa_override=false;g.send_action("place");await g.wait_idle()
	g.check(not g.departure.riding and g.player.active,"normal exit returns active walking camera")
	g.check(g.evening.snapshot()==original_evening and g.rescue.can_return() and gear.route_events==original_route and g.state.events.count("day_one_completed")==1,"free ride never replays rescue or emits duplicate ending")
	g.save_path="user://stage29_home_free.json";g.restore_game();await physics_frame
	gear=g.departure.gear
	g.check(g.evening.complete and gear.dressed(),"home free-play checkpoint remains loadable")
	await g.qa_at("gear_bench","interact","gear_remove_free")
	g.check(gear.held!="" and gear.held in OutpostEquipment.WEAR,"ordinary clothing removal remains available after completion")
	var removed:String=gear.held
	await g.qa_at("gear_bench","place","gear_return")
	g.check(gear.held=="" and gear.slots[removed]=="rack" and g.cabin.targets[removed].collision_layer==2,"returned item stays re-pickable")
	await g.qa_at(removed,"interact","gear_pick");await g.qa_direct("primary","");await g.qa_direct("interact","")
	g.check(gear.dressed() and g.evening.snapshot()==original_evening,"repeat wear/remove cycle preserves history")
	g.check(g.state.events.count("day_one_completed")==1 and original_events.all(func(x):return x in g.state.events),"all existing narrative events preserved")
	print("STAGE29_FREE_EXPLORATION ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
