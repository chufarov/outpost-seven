extends SceneTree
# Focused entry point: only the prior completed departure is a fixture. Every
# rescue progression action uses the actual scene, player input and transaction.
func _init()->void:
	call_deferred("run")
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.save_path="user://rescue_focused_qa.json"
	g.state.bed=4;g.state.support_requested=true;g.state.call_ack=true;g.state.call_emitted=true;g.state.map_marked=true;g.state.call_pending=false
	for id in OutpostEquipment.WEAR:
		g.departure.gear.slots[id]="worn";g.departure.gear.secured[id]=true
	for id in OutpostEquipment.PACK:g.departure.gear.slots[id]="bag"
	g.departure.gear.slots.bag="rack_vehicle";g.departure.gear.strap_left=true;g.departure.gear.strap_right=true
	g.departure.gear.arrived=true
	var p:Vector3=g.cabin.surface.position_at(g.cabin.surface.length-53.)
	g.cabin.sled.position=p+Vector3.UP*.62;g.cabin.sled.rotation=Vector3.ZERO
	g.cabin.sled.freeze=true
	g.player.active=true;g.player.position=p+Vector3(1,.1,0);g.player.eye.position=Vector3(0,1.73,0)
	g.alarm_sound.stop();g.refresh()
	await process_frame
	await preload("res://tests/rescue_route_qa.gd").run(g)
	var ok:bool=g.qa_fails==0 and g.rescue.can_return()
	print("OUTPOST_RESCUE_FOCUSED ",g.qa_checks-g.qa_fails,"/",g.qa_checks," completed=",ok)
	g.shutdown(0 if ok else 1)
