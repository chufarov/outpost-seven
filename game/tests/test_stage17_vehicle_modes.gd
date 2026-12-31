extends SceneTree
# Physical key bindings, both vehicle modes, real rigid-body motion, persistence.
const Profile=preload("res://interactions/interaction_profile.gd")
func _initialize()->void:call_deferred("run")
func key(code:Key,on:bool=true)->InputEventKey:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=on;return e
func press(g:Node,action:String,code:Key,on:bool=true)->void:
	if on:Input.action_press(action)
	else:Input.action_release(action)
	g._input(key(code,on))
func ticks(n:int)->void:
	for i in range(n):await physics_frame
func speed_wait(s:OutpostSnowmobile,forward:bool)->void:
	for i in range(200):
		if (s.forward_speed>1.0 if forward else s.forward_speed<-.7):return
		await physics_frame
func stop_wait(d:DepartureController)->void:
	for i in range(300):
		if d.easy_stopped():return
		await physics_frame
func parked_wait(d:DepartureController)->void:
	for i in range(360):
		if d.easy_stopped() and d.cabin.sled.parking:return
		await physics_frame
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage17_vehicle_modes_qa.json"
	var d:DepartureController=g.departure;var s:OutpostSnowmobile=g.cabin.sled
	var p:Profile=g.interaction_profile
	g.check(p.vehicle_mode==0,"ordinary mode default on clean preferences")
	g.check(Profile.action_text("vehicle_engine")=="R" and Profile.action_text("vehicle_radio")=="Q","default driving R and Q")
	g.check(Profile.action_text("recenter")=="C" and Profile.action_text("ride_view")=="B","default camera C and B")
	g.check(p.conflict("vehicle_engine",key(KEY_R))=="","R safely shares walking radio context")
	g.check(not p.bind("vehicle_engine",key(KEY_W)),"engine key cannot overwrite accelerator")
	var user_path:="user://qa_vehicle_preferences.cfg"
	var menu:OutpostInteractionSettings=g.interaction_menu
	menu.config_path=user_path
	menu.open();menu.select_vehicle_mode(1);menu.close()
	g.check(p.vehicle_mode==0,"cancel leaves ordinary mode")
	menu.open();menu.select_vehicle_mode(1)
	g.check(menu.draft.bind("vehicle_engine",key(KEY_H)) and menu.draft.bind("vehicle_radio",key(KEY_J)) and menu.draft.bind("ride_view",key(KEY_K)),"vehicle actions can be rebound independently")
	menu.apply()
	var copy:=Profile.new()
	g.check(copy.load_from(user_path)==OK and copy.vehicle_mode==1 and Profile.binding_text(copy.requested_event("vehicle_engine"))=="H" and Profile.binding_text(copy.requested_event("vehicle_radio"))=="J","mode and bindings persist")
	g.check(Profile.action_text("ride_view")=="K","camera binding applied")
	menu.open();menu.select_vehicle_mode(0)
	g.check(menu.draft.bind("vehicle_engine",key(KEY_R)) and menu.draft.bind("vehicle_radio",key(KEY_Q)) and menu.draft.bind("ride_view",key(KEY_B)),"return default keys")
	menu.apply();g.pause_panel.hide()
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	await g.qa_at("dash_snow","primary","clear_dash_snow");await g.qa_at("mount","place","gear_mount")
	await ticks(6)
	g.check(d.riding and not s.engine_on,"ordinary mount leaves engine off")
	press(g,"interact",KEY_E);press(g,"interact",KEY_E,false)
	g.check(s.tether and d.manual_start,"legacy E shortcut connects tether in ordinary mode")
	press(g,"vehicle_engine",KEY_R)
	g.check(s.engine_on and s.tether and s.ignition and s.parking and not d.manual_start,"R starts automatically even after E, keeps parking brake until gas")
	press(g,"vehicle_engine",KEY_R,false)
	press(g,"vehicle_radio",KEY_Q);g.check(not g.state.call_ack,"Q with idle channel does not fabricate story")
	press(g,"vehicle_radio",KEY_Q,false)
	press(g,"forward",KEY_W);await speed_wait(s,true)
	g.check(s.forward_speed>1. and not s.parking,"W releases parking and drives")
	press(g,"forward",KEY_W,false)
	press(g,"back",KEY_S)
	await parked_wait(d)
	g.check(s.parking and d.easy_stopped() and not s.reverse and d.reverse_armed,"first S stops and arms reverse without moving backwards")
	await ticks(12);g.check(s.parking and not s.reverse,"holding first S cannot select reverse")
	press(g,"back",KEY_S,false);await ticks(4)
	press(g,"back",KEY_S);await speed_wait(s,false)
	g.check(s.reverse and s.forward_speed<-.7 and d.back_reverse_active,"second S drives in physical reverse")
	press(g,"forward",KEY_W);await ticks(4)
	g.check(s.brake_target>.9 and s.throttle_target==0. and s.reverse,"W during reverse brakes, does not switch gear in motion")
	press(g,"back",KEY_S,false)
	await parked_wait(d)
	g.check(s.reverse and d.easy_stopped() and s.parking,"reverse reaches a real stop")
	press(g,"forward",KEY_W,false);await ticks(3)
	press(g,"forward",KEY_W);await speed_wait(s,true)
	g.check(not s.reverse and s.forward_speed>1.,"fresh W after reverse stop drives forward")
	press(g,"vehicle_engine",KEY_R);press(g,"vehicle_engine",KEY_R,false)
	press(g,"forward",KEY_W,false)
	for i in range(360):
		await physics_frame
		if d.stop_request==0:break
	g.check(d.riding and s.parking and not s.engine_on and not s.tether,"R safely shuts off while staying seated")
	await ticks(4)
	press(g,"place",KEY_F);press(g,"place",KEY_F,false);await g.wait_idle()
	g.check(not d.riding and g.player.camera.current,"ordinary F exits")
	# Explicit realistic mode persisted in settings; input must no longer invoke
	# automatic startup or exit from an unsafe state.
	menu.open();menu.select_vehicle_mode(1);menu.apply();g.pause_panel.hide()
	g.check(p.vehicle_mode==1,"realistic selected in settings")
	g.check(g.perform("place","mount"),"realistic re-mount")
	await g.wait_idle();await ticks(8)
	press(g,"forward",KEY_W);await ticks(5);press(g,"forward",KEY_W,false)
	g.check(not s.engine_on and not s.ignition and not s.tether and s.parking,"realistic W cannot start")
	press(g,"vehicle_engine",KEY_R);press(g,"vehicle_engine",KEY_R,false)
	g.check(s.ignition and not s.tether and not s.engine_on,"realistic R switches ignition only")
	g.send_action("primary",true);await ticks(50);g.send_action("primary",false)
	g.check(not s.engine_on,"realistic starter requires tether")
	press(g,"interact",KEY_E);press(g,"interact",KEY_E,false)
	g.check(s.tether,"manual E connects tether")
	g.send_action("primary",true);await ticks(60);g.send_action("primary",false)
	g.check(s.engine_on and s.parking,"manual starter keeps parking brake")
	press(g,"stand",KEY_SPACE);press(g,"stand",KEY_SPACE,false)
	press(g,"forward",KEY_W);await speed_wait(s,true)
	g.check(s.forward_speed>1.,"manual driving works")
	press(g,"place",KEY_F);press(g,"place",KEY_F,false)
	g.check(d.riding and d.stop_request==0 and s.engine_on,"realistic F rejects moving exit without auto-stop")
	press(g,"forward",KEY_W,false);press(g,"back",KEY_S)
	await stop_wait(d);await ticks(4)
	g.check(not s.reverse and not s.parking,"realistic S brakes but does not automatically park or reverse")
	press(g,"back",KEY_S,false);press(g,"back",KEY_S);await ticks(3)
	g.check(not s.reverse,"realistic second S remains brake")
	press(g,"back",KEY_S,false)
	press(g,"stand",KEY_SPACE);press(g,"stand",KEY_SPACE,false)
	press(g,"reverse",KEY_V);press(g,"reverse",KEY_V,false)
	g.check(s.reverse and s.parking,"manual V selects reverse when stopped")
	press(g,"reverse",KEY_V);press(g,"reverse",KEY_V,false)
	press(g,"vehicle_engine",KEY_R);press(g,"vehicle_engine",KEY_R,false)
	press(g,"interact",KEY_E);press(g,"interact",KEY_E,false)
	g.check(s.parking and not s.engine_on and not s.ignition and not s.tether,"manual shutdown sequence")
	# Test actual mounted radio state transition, without completing unrelated coffee.
	g.state.call_emitted=true
	press(g,"vehicle_radio",KEY_Q);press(g,"vehicle_radio",KEY_Q,false)
	g.check(g.state.call_ack and g.state.events.count("call_acknowledged")==1,"Q accepts actual dispatcher event mounted")
	press(g,"vehicle_radio",KEY_Q);press(g,"vehicle_radio",KEY_Q,false)
	g.check(not g.state.support_requested,"Q does not skip map marking")
	g.state.map_marked=true
	press(g,"vehicle_radio",KEY_Q);press(g,"vehicle_radio",KEY_Q,false)
	g.check(g.state.support_requested and g.state.events.count("support_requested")==1,"Q confirms marked rescue zone mounted")
	press(g,"place",KEY_F);press(g,"place",KEY_F,false);await g.wait_idle()
	g.check(not d.riding and g.player.camera.current,"realistic safe dismount after full manual stop")
	DirAccess.remove_absolute(user_path)
	print("STAGE17_VEHICLE_MODES ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
