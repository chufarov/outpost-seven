extends SceneTree
# Real Godot cabin, same camera/light for both states. The optional external GLB is
# for verifying a candidate against an older PCK, not a loading path used by the game.
func _initialize()->void:
	call_deferred("run")

var original_furniture:Node3D
var new_furniture:Node3D

func candidate(file:String)->Node3D:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(file,state)!=OK:
		return null
	return doc.generate_scene(state) as Node3D

func capture(node:Node3D,camera:Camera3D,eye:Vector3,target:Vector3,label:String,out:String)->bool:
	camera.global_position=eye
	camera.look_at(target,Vector3.UP)
	for on in [false,true]:
		node.visible=on
		if is_instance_valid(new_furniture) and is_instance_valid(original_furniture):
			new_furniture.visible=on
			original_furniture.visible=not on
		await process_frame
		RenderingServer.force_draw(false,0.)
		await process_frame
		var im:=root.get_texture().get_image()
		if im==null or im.is_empty():
			return false
		var path:=out.path_join(label+("_after" if on else "_before")+".png")
		if im.save_png(path)!=OK:
			return false
		print("KITCHEN_CAPTURE ",path," ",im.get_size())
	return true

func run()->void:
	var out:="user://stage23-kitchen"
	var glb:=""
	var sink_file:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--candidate-glb="):
			glb=a.trim_prefix("--candidate-glb=")
		if a.begins_with("--candidate-furniture="):
			sink_file=a.trim_prefix("--candidate-furniture=")
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(2)
		return
	RenderingServer.render_loop_enabled=false
	var game=load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.state.bed=4
	game.player.active=false
	game.alarm_sound.stop()
	game.overlay.hide()
	game.set_process(false)
	game.set_physics_process(false)
	game.player.set_process(false)
	game.player.set_physics_process(false)
	game.cabin.sled.freeze=true
	game.cabin.visual_profile.choose(0)
	game.cabin.apply_visual_settings()
	game.cabin.weather.apply_phase(1,true)
	game.cabin.set_interior_light(true)
	var lamp:=game.cabin.get_node_or_null("KitchenWarmTaskLight") as Light3D
	if lamp!=null:
		lamp.visible=true
	var detail:=game.cabin.get_node_or_null("stage23_drying_rack") as Node3D
	if detail==null and not glb.is_empty():
		detail=candidate(glb)
		if detail==null:
			await game.shutdown(4)
			return
		game.cabin.add_child(detail)
		detail.position=Vector3(3.02,0.98,-1.92)
	if detail==null:
		push_error("Missing field kitchen in the loaded game.")
		await game.shutdown(3)
		return
	original_furniture=game.cabin.get_node_or_null("cabin_furniture")
	new_furniture=game.cabin.get_node_or_null("cabin_furniture_stage23")
	if new_furniture==null and not sink_file.is_empty():
		new_furniture=candidate(sink_file)
		if new_furniture==null:
			await game.shutdown(5)
			return
		game.cabin.add_child(new_furniture)
	elif new_furniture!=null and original_furniture==null:
		original_furniture=(load("res://assets/cabin_furniture.glb") as PackedScene).instantiate()
		game.cabin.add_child(original_furniture)
		original_furniture.position=Vector3.ZERO
	var camera:=Camera3D.new()
	game.add_child(camera)
	camera.fov=65.
	camera.near=.04
	camera.make_current()
	var good:=await capture(detail,camera,Vector3(1.33,1.66,-.48),Vector3(2.91,1.10,-1.93),"worktop",out)
	good=await capture(detail,camera,Vector3(2.55,1.53,-1.30),Vector3(3.03,1.10,-1.92),"rack",out) and good
	if is_instance_valid(new_furniture):
		good=await capture(detail,camera,Vector3(3.12,1.56,-1.23),Vector3(3.61,1.05,-1.94),"sink",out) and good
	await game.shutdown(0 if good else 1)
