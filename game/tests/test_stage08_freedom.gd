extends SceneTree
# Real Main scene and real transaction/input entry point. The one deadline
# boundary fixture seeds elapsed duty time near threshold; no story flags advanced.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g)
	g.save_path="user://stage08_freedom_test.json"
	await physics_frame
	g.check(g.interaction_profile.preset==2 and g.selector.cone_degrees>=25.,"default Free interaction profile integrated")
	g.send_action("stand");await g.wait_idle();g.send_action("stand",false)
	g.check(g.state.bed==4 and g.player.active and not g.state.events.has("alarm_off") and not g.state.events.has("blanket_folded"),"can rise directly without mandatory alarm or blanket")
	await g.qa_at("house_switch","interact","toggle_house_light")
	g.check(g.state.house_light_on,"light before coffee")
	var old_bed:bool=g.state.zone_lights.bedside
	await g.qa_at("bedside_switch","interact","toggle_bedside")
	g.check(g.state.zone_lights.bedside!=old_bed and g.state.house_light_on,"bedside light independent")
	await g.qa_at("entry","interact","toggle_entry")
	g.check(g.state.entry_open and not g.state.support_requested and g.state.sips==0,"door available before story and coffee")
	# Walk from doorway to the veranda, not a cutscene.
	g.player.position=Vector3(3.65,.03,.77);g.player.eye.position=Vector3(0,1.73,0);g.player.aim_at(Vector3(5.2,1.73,.77))
	Input.action_press("forward")
	for _i in range(75):await physics_frame
	Input.action_release("forward")
	g.check(g.player.position.x>4.20,"WASD exit before story trigger")
	await g.qa_at("chair_window","interact","free_sit")
	g.check(g.state.seated_id=="chair_window" and not g.player.active,"free chair interaction independent of task")
	g.save_game();g.restore_game()
	g.check(g.state.seated_id=="chair_window" and not g.player.active,"seated state persisted")
	g.send_action("stand");await g.wait_idle();g.send_action("stand",false)
	g.check(g.state.seated_id=="" and g.player.active,"stand from chair, movement restored")
	# Early equipment (all via the same ray-driven actions as the player).
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","")
		await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed() and not g.state.support_requested,"all gear can be dressed before call")
	await g.qa_at("gear_bench","interact","gear_remove_free")
	g.check(g.departure.gear.held=="glove_r","remove one glove before call")
	await g.qa_at("gear_bench","place","gear_return")
	g.check(g.departure.gear.slots.glove_r=="rack" and g.departure.gear.slots.glove_l=="worn","right glove returned without losing left")
	await g.qa_at("glove_r","interact","gear_pick");await g.qa_direct("primary","");await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed(),"re-equip removed glove")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	g.check(g.resolve("place","mount")=="gear_mount" and not g.state.support_requested,"free snowmobile allowed with safe clothing but no mission")
	await g.qa_at("mount","place","gear_mount")
	g.check(g.departure.riding,"actual free vehicle mount")
	g.send_action("place");await g.wait_idle()
	g.check(not g.departure.riding and not g.departure.gear.arrived,"free ride exits without advancing rescue")
	# Isolated deadline boundary; all later progression by normal radio actions.
	g.state.duty_elapsed=g.DUTY_CALL_DELAY-.10
	await create_timer(1.25).timeout
	g.check(g.state.call_emitted and g.state.sips==0 and g.state.events.has("dispatch_without_coffee"),"backup dispatch received with zero coffee")
	await g.qa_direct("radio","")
	g.check(g.state.call_ack,"worn portable radio can accept incident")
	g.save_game();g.restore_game()
	g.check(g.state.call_ack and g.state.sips==0 and g.state.house_light_on and g.state.zone_lights.bedside!=old_bed,"alternate story and zone lights persisted")
	print("OUTPOST_STAGE08_FREEDOM_QA ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
