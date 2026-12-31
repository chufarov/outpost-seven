extends SceneTree
# Diagnostic camera placements only; the scenes and loaded checkpoints are real.
# Saves are copies from a completed full-route QA, not user data.
var g:Node
var out:="user://captures07"
func _initialize()->void:call_deferred("run")
func shot(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+name+".png")
	print("CAPTURE07 ",name," ",root.size)
	RenderingServer.render_loop_enabled=false
func checkpoint(path:String)->void:
	g.save_path="user://"+path+".json";g.restore_game()
	await physics_frame;await physics_frame
func camera_at(p:Vector3,target:Vector3,eye:float=1.73)->void:
	g.player.active=false;g.player.position=p;g.player.velocity=Vector3.ZERO;g.player.eye.position=Vector3(0,eye,0);g.player.aim_at(target)
	await physics_frame;g.player.aim_at(target)
func outside(x:float,z:float)->Vector3:return Vector3(x,g.cabin.surface.height_at(x,z)+.06,z)
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.overlay.hide()
	await shot("02_wake")
	await checkpoint("outpost7_qa") # Actual morning save following the first radio call.
	await camera_at(Vector3(-.7,.03,.7),Vector3(1.7,1.24,-1.92))
	await shot("04_kitchen")
	g.player.active=true
	await g.qa_at("mug","interact","pick")
	await camera_at(Vector3(-.75,.03,.45),Vector3(0,1.55,2.4))
	await shot("05_coffee_in_hand")
	await checkpoint("outpost7_ready_qa")
	await camera_at(outside(8.35,6.1),g.cabin.sled.global_position+Vector3(0,.35,0))
	await shot("10_snowmobile")
	await camera_at(outside(10,11),Vector3(0,1.7,0))
	await shot("09_house_outside")
	g.player.active=true
	await g.qa_at("mount","place","gear_mount")
	await g.wait_idle()
	if g.departure.riding:
		g.cabin.sled.ride_camera.rotation.x=-.25
		await shot("11_driver_view")
	await checkpoint("outpost7_return_qa")
	var p:Vector3=g.cabin.surface.position_at(370.)
	var next:Vector3=g.cabin.surface.position_at(430.)
	await camera_at(outside(p.x-1.6,p.z-2.0),next+Vector3.UP)
	await shot("13_forest_route_and_tracks")
	var lp:Vector3=g.cabin.surface.position_at(g.cabin.surface.length-53.)
	await camera_at(outside(lp.x-4.,lp.z-4.),Vector3(lp.x-4,g.cabin.surface.height_at(lp.x-4,839)+1.2,850))
	await shot("15_lake")
	await checkpoint("outpost7_ready_qa")
	g.player.active=false;g.player.position=outside(9.5,6.5);g.player.rotation=Vector3.ZERO
	g.body.display_body=true;g.body.animate_pose(.1,g.player,false)
	for mesh in g.body.groups:
		if String(mesh.name).begins_with("ShadowHead"):mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var c:=Camera3D.new();g.add_child(c);c.fov=52.;c.position=g.player.position+Vector3(-.3,1.00,-3.15);c.look_at(g.player.position+Vector3.UP*.95);c.current=true
	var l:=OmniLight3D.new();l.position=g.player.position+Vector3(-1,2,-1);l.light_energy=1.1;l.omni_range=4;g.add_child(l)
	await shot("06_actual_character_service_camera")
	await g.shutdown(0)
