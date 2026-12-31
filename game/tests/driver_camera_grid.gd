extends SceneTree
# Real game mount, equipped hands, physics-controlled ride; optional true viewport PNG.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage10_driver_qa.json"
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","")
		await g.qa_direct("interact","")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	await g.qa_at("mount","place","gear_mount")
	await g.wait_idle()
	g.send_action("ride_view")
	for i in range(45):await physics_frame
	g.check(g.departure.riding and g.departure.mount_remaining<=0.,"real mount completed")
	var s:OutpostSnowmobile=g.cabin.sled
	var p:=s.global_position
	g.send_action("interact");g.send_action("ignition")
	g.send_action("primary",true)
	for i in range(60):await physics_frame
	g.send_action("primary",false)
	g.check(s.engine_on and s.tether and s.ignition,"actual ignition sequence")
	g.send_action("stand")
	g.check(not s.parking,"parking brake released")
	g.send_action("lights")
	g.departure.qa_override=true
	# Use actual road-following physics to get away from the cabin and its obstacles.
	var first_progress:float=g.cabin.surface.nearest(s.global_position).progress
	var route:Dictionary=await g.qa_drive_to(first_progress+35.,1800)
	g.check(route.ok and route.distance>20.,"physical approach to open road")
	p=s.global_position
	var progress:float=g.cabin.surface.nearest(p).progress
	var target:=g.cabin.surface.position_at(progress+15.) as Vector3
	var direction:=(target-p).slide(Vector3.UP).normalized()
	var front:=s.global_basis.z.slide(Vector3.UP).normalized()
	var steer:=clampf(atan2(front.cross(direction).dot(Vector3.UP),front.dot(direction))*1.35,-1.,1.)
	s.set_commands(1.,0.,steer)
	for i in range(150):
		await physics_frame
		if s.speed_ms>2. and s.global_position.distance_to(p)>1.5:break
	await process_frame
	g.check(s.speed_ms>1. and s.global_position.distance_to(p)>1.,"actually driving, not parked")
	check_pose(g,"straight")
	# Screenshot from the actual game while moving, only when rendering is available.
	var capture:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):capture=arg.trim_prefix("--capture=")
	if capture!="" and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		if img!=null and not img.is_empty():img.save_png(capture);print("CAPTURE real moving viewport ",capture," speed=",s.speed_ms)
	s.set_commands(.5,0.,.85)
	for i in range(35):await physics_frame
	await process_frame
	check_pose(g,"left")
	s.set_commands(.5,0.,-.85)
	for i in range(55):await physics_frame
	await process_frame
	check_pose(g,"right")
	s.set_commands(0.,1.,0.)
	for i in range(140):await physics_frame
	g.departure.qa_override=false
	print("STAGE10_DRIVER ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)


var candidates:Dictionary={}
func check_pose(g:Node,label:String)->void:
	var cam:Camera3D=g.cabin.sled.ride_camera
	var b:=g.body as NathanBodyVisual
	for bz in [-.33,-.38,-.43,-.48,-.53]:
		b.position.z=bz
		b.animate_seated(true,true,g.cabin.stage09_hand_preview)
		g.departure.align_driver_arms(b)
		var errs:Array[float]=g.departure.driver_arm_error
		var points:Array[Vector3]=[]
		for i in range(2):
			var h:Node3D=g.departure.ride_hands[i]
			var side:="R" if i==0 else "L"
			if i==0 and g.cabin.stage09_hand_preview:
				var sk:=h.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
				points.append(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Palm")).origin))
				points.append(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Forearm")).origin))
			else:
				var sk:Skeleton3D=b.skeleton
				points.append(sk.to_global(sk.get_bone_global_pose(b.bones["hand_"+side]).origin))
				points.append(sk.to_global(sk.get_bone_global_pose(b.bones["lower_"+side]).origin))
		for y in [1.05,1.10,1.15,1.20,1.25]:
			for z in [-.20,-.25,-.30,-.35,-.40,-.45]:
				if z<bz-.05:continue
				g.cabin.sled.camera_pivot.position=Vector3(0,y,z)
				for fov in [108.,112.,116.,120.]:
					cam.fov=fov
					for pitch in [-.45,-.50,-.55,-.60,-.65]:
						cam.rotation.x=pitch
						var margin:=10000.
						for pt in points:
							var screen:=cam.unproject_position(pt)
							var m:=minf(minf(screen.x,1280.-screen.x),minf(screen.y,720.-screen.y))
							if cam.is_position_behind(pt):m=-1000.
							margin=minf(margin,m)
						var key:=str([bz,y,z,fov,pitch])
						var score:=margin-maxf(errs[0],errs[1])*2000.
						var prior:float=candidates.get(key,10000.)
						candidates[key]=minf(prior,score)
	if label=="right":
		var keys:=candidates.keys()
		keys.sort_custom(func(a,b):return candidates[a]>candidates[b])
		for i in range(mini(30,keys.size())):print("GRID ",keys[i]," min_margin_minus_error=",candidates[keys[i]])
