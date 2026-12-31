extends SceneTree
# Compatible with .23 and .24. Same camera, inputs, frame count, light and GPU
# backend for paired capture. Fixed steps are not a performance benchmark.
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
func aim(g:Node,id:String,p:Vector3)->void:
	g.player.position=p;g.player.restore_stance(1.16,true);await ticks(3)
	g.player.aim_at(g.cabin.targets[id].global_position);await ticks(3)
	g.player.aim_at(g.cabin.targets[id].global_position);g.selector.clear()
func activate(g:Node)->void:
	var e:=InputEventAction.new();e.action="interact";e.pressed=true;g._input(e)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):output=arg.trim_prefix("--frames=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=true;g.state.house_light_on=true;g.state.zone_lights.kitchen=true;g.overlay.hide();g.refresh()
	var w:CabinHouseholdWorld=g.cabin.household_world
	await aim(g,"fridge",Vector3(-.25,0,-.96));activate(g);await ticks(26);await snap("01_fridge_bare")
	await g.wait_idle()
	g.departure.gear.slots.glove_r="worn";g.refresh()
	await aim(g,"drawer_0",Vector3(.34,0,-.84));activate(g);await ticks(27);await snap("02_drawer_glove")
	await g.wait_idle()
	g.household.drawer_open.drawer_0=false;g.household.drawer_fraction.drawer_0=0.;g.household.breakfast_ready=true;g.household.meal_count=0;w.update(g.household,g.player,true)
	g.departure.gear.slots.glove_r="rack";g.refresh()
	await aim(g,"breakfast",Vector3(.51,0,-1.03));activate(g);await ticks(12);await snap("03_breakfast_reach");await ticks(26);await snap("04_breakfast_lift");await ticks(10);await snap("05_breakfast_bite")
	await g.shutdown(0)
