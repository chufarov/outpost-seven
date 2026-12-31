extends SceneTree
# Test the new default controls through the actual input events and physical sled.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in range(n):await physics_frame
var photo_dir:=""
func photo(name:String)->void:
	if photo_dir=="" or DisplayServer.get_name()=="headless":return
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	root.get_texture().get_image().save_png(photo_dir.path_join(name+".png"))
func accelerate_until(s:OutpostSnowmobile)->void:
	# Bounded test interval: stop at a measured moving speed rather than drive blindly
	# into a nearby obstacle when each fixed render step advances multiple physics ticks.
	for i in range(120):
		if s.speed_ms>1.3:return
		await physics_frame
func release_all()->void:
	for a in ["forward","back","left","right"]:Input.action_release(a)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--easy-photos="):photo_dir=a.trim_prefix("--easy-photos=")
	if photo_dir!="":DirAccess.make_dir_recursive_absolute(photo_dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage17_easy_drive_qa.json";await g.qa_direct("stand","")
	# Preserve the real winter gear/mission constraints, not a bypassed vehicle.
	g.check(g.resolve("place","mount").begins_with("!"),"mount still requires equipment")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed(),"winter gear actually worn")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	await g.qa_at("mount","place","gear_mount")
	await ticks(6)
	var d:DepartureController=g.departure;var s:OutpostSnowmobile=g.cabin.sled
	g.check(d.riding and d.third_person and not s.engine_on,"mount stays safe, camera still third person")
	g.check(d.hint("").contains("W или I"),"on-screen one-step start guide");await photo("01_mount_start")
	# A fresh W input starts and drives without E/I/LMB/Space.
	Input.action_press("forward");g.send_action("forward")
	g.check(s.engine_on and s.ignition and s.tether and not s.parking,"W starts complete safe sequence")
	await accelerate_until(s)
	g.check(s.speed_ms>1.0 and s.throttle_target>.9,"W produces real physical acceleration");await photo("02_driving")
	var moving_speed:=s.speed_ms
	Input.action_press("back");g.send_action("back");await ticks(2)
	g.check(s.throttle_target==0. and s.brake_target==1.,"S wins against simultaneous W")
	Input.action_release("forward");g.send_action("forward",false)
	for i in range(240):
		await physics_frame
		if s.parking:break
	g.check(s.speed_ms<.45 and s.parking and s.engine_on,"S brakes and automatically holds the stopped sled")
	g.check(s.speed_ms<moving_speed,"vehicle actually decelerated by physics")
	Input.action_release("back");g.send_action("back",false);await ticks(4)
	g.check(s.parking and s.throttle_target==0.,"releasing S preserves parking hold");await photo("03_auto_hold")
	print("RESUME before: ",s.speed_ms," velocity=",s.linear_velocity," contacts=",s.contacts," blocked=",d.blocked_until_release," parking=",s.parking," gas=",Input.is_action_pressed("forward")," brake=",Input.is_action_pressed("back"))
	Input.action_press("forward");g.send_action("forward");print("RESUME after press: ",s.engine_on," parking=",s.parking," stop=",d.stop_request);await accelerate_until(s)
	print("RESUME after drive: ",s.speed_ms," parking=",s.parking," gas=",s.throttle_target," brake=",s.brake_target," pos=",s.position," contacts=",s.contacts)
	g.check(s.engine_on and not s.parking and s.speed_ms>1.0,"fresh W releases parking and drives")
	# I stops while moving but leaves player seated.
	g.send_action("ignition")
	g.check(d.stop_request==1 and d.riding and s.throttle_target==0. and s.brake_target==1.,"I requests gradual park")
	Input.action_release("forward");g.send_action("forward",false)
	for i in range(360):
		await physics_frame
		if d.stop_request==0:break
	g.check(d.riding and d.stop_request==0 and s.parking and not s.engine_on and not s.ignition and not s.tether,"I ends in safe parked state without dismount")
	await ticks(4)
	g.send_action("ignition")
	g.check(s.engine_on and s.ignition and s.tether and not s.parking,"single I restarts from parked seat")
	Input.action_press("forward");g.send_action("forward");await accelerate_until(s)
	print("F before: ",s.speed_ms," parking=",s.parking," gas=",s.throttle_target," contacts=",s.contacts," pos=",s.position);g.check(s.speed_ms>1.0,"real movement before F request")
	g.send_action("place")
	g.check(d.stop_request==2 and d.riding and d.exit_remaining==0.,"F does not teleport or exit moving sled");await photo("04_braking_exit")
	g.check(s.brake_target==1. and s.throttle_target==0.,"F cancels acceleration even with W held")
	Input.action_release("forward");g.send_action("forward",false)
	for i in range(480):
		await physics_frame
		if not d.riding:break
	g.check(not d.riding and s.parking and not s.engine_on and not s.ignition and not s.tether,"F brakes, parks, switches off and dismounts")
	g.check(g.player.camera.current and g.player.active,"returns to first person with walking controls")
	# A held key carried through mount must not start a vehicle by accident.
	g.check(g.perform("place","mount"),"second mount available without removing gear")
	Input.action_press("forward");g.send_action("forward")
	await g.wait_idle();await ticks(6)
	g.check(d.riding and not s.engine_on and d.blocked_until_release,"held W during boarding cannot start")
	Input.action_release("forward");g.send_action("forward",false);await ticks(4)
	g.check(not d.blocked_until_release,"release clears mount interlock")
	g.send_action("place");await g.wait_idle()
	g.check(not d.riding and s.parking,"F exits an unstarted parked sled")
	release_all()
	print("STAGE17_EASY_DRIVE ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
