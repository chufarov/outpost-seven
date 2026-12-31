extends SceneTree
# Actual player gear, real motion/contacts, recording of the runtime pose and optional rendered frames.
var frames:Array=[]
var video_dir:=""
var frame_index:=0
var max_foot:=0.
var max_hand:=0.
var max_sole:=0.
var pitch_min:=10.
var pitch_max:=-10.
var roll_min:=10.
var roll_max:=-10.
var max_acc:=0.
var max_bump:=0.
var rest:Dictionary={}
var head_clips:=0
var max_mount_ankle_error:=0.
var min_swing_clearance:=1.0
func _initialize()->void:call_deferred("run")
func run()->void:
	var report:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--video-dir="):video_dir=arg.trim_prefix("--video-dir=")
		if arg.begins_with("--pose-report="):report=arg.trim_prefix("--pose-report=")
	if video_dir!="":
		DirAccess.make_dir_recursive_absolute(video_dir)
		RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage13_rider_qa.json"
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","")
		await g.qa_direct("interact","")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	var s:OutpostSnowmobile=g.cabin.sled
	for key in g.body.rest_global:rest[key]=xform(g.body.rest_global[key])
	# Real gate and transaction, from the right and left running boards.
	await mount_side(g,1.,"mount_R",true)
	g.check(g.departure.mount_side>0. and g.departure.riding,"right-side mount completed")
	check_contacts(g,"right-side seat")
	g.send_action("place")
	for i in range(90):
		await physics_frame
		if i%4==0 and g.departure.riding:sample_pose(g,"dismount_R",false)
		if not g.departure.riding:break
	await g.wait_idle()
	g.check(not g.departure.riding and g.player.camera.current,"right-side dismount complete")
	await mount_side(g,-1.,"mount_L",true)
	g.check(g.departure.mount_side<0. and g.departure.riding,"left-side mount completed")
	check_contacts(g,"left-side seat")
	g.send_action("interact");g.send_action("ignition");g.send_action("primary",true)
	for i in range(60):await physics_frame
	g.send_action("primary",false);g.send_action("stand");g.send_action("lights")
	g.headlamp.set_mode(1)
	g.departure.qa_override=true
	var progress0:float=g.cabin.surface.nearest(s.global_position).progress
	var route:Dictionary=await g.qa_drive_to(progress0+35.,1800)
	g.check(route.ok and route.distance>20.,"physical approach to open road")
	var p:=s.global_position
	var progress:float=g.cabin.surface.nearest(p).progress
	var target:=g.cabin.surface.position_at(progress+15.) as Vector3
	var move:=(target-p).slide(Vector3.UP).normalized()
	var steer:=clampf(atan2(s.global_basis.z.slide(Vector3.UP).normalized().cross(move).dot(Vector3.UP),s.global_basis.z.slide(Vector3.UP).normalized().dot(move))*1.35,-1.,1.)
	# Orbit from center to oblique view using same camera input state, while riding.
	g.departure.look_yaw=.63
	s.set_commands(1.,0.,steer)
	for i in range(115):
		await physics_frame
		measure(g)
		if i%4==0:sample_pose(g,"accelerate",true)
	g.check(s.speed_ms>1. and s.global_position.distance_to(p)>1.,"moving from real throttle")
	s.set_commands(.5,0.,.85)
	for i in range(40):
		await physics_frame
		measure(g)
		if i%4==0:sample_pose(g,"left_turn",true)
	s.set_commands(.5,0.,-.85)
	for i in range(48):
		await physics_frame
		measure(g)
		if i%4==0:sample_pose(g,"right_turn",true)
	s.set_commands(0.,1.,0.)
	for i in range(140):
		await physics_frame
		measure(g)
		if i<52 and i%4==0:sample_pose(g,"brake",true)
	g.check(s.speed_ms<.45,"physical braking reaches safe stop")
	g.check(head_clips==0,"head mesh never rendered inside transition eye")
	g.check(max_mount_ankle_error<.035 and min_swing_clearance>.02,"swing boot clears saddle with reachable ankle")
	print("MOUNT_FOOT max_error=",max_mount_ankle_error," saddle_clearance=",min_swing_clearance)
	g.check(max_foot<.015 and max_sole<.015,"both boot soles stay at boards during real driving")
	g.check(max_hand<.035,"both wrists remain reachable during real driving")
	g.check(pitch_max-pitch_min>.025 and roll_max-roll_min>.035 and max_acc>.5,"distinct physics-driven pitch and roll, no static rider")
	print("RIDER_METRICS max_foot=",max_foot," max_sole=",max_sole," max_hand=",max_hand," pitch_range=",pitch_max-pitch_min," roll_range=",roll_max-roll_min," max_acc=",max_acc," bump=",max_bump)
	g.departure.qa_override=false
	g.send_action("stand");g.send_action("ignition");g.send_action("interact");g.send_action("place")
	for i in range(102):
		await physics_frame
		if i%4==0 and g.departure.riding:sample_pose(g,"dismount_L",true)
		if not g.departure.riding:break
	await g.wait_idle()
	g.check(not g.departure.riding and g.player.camera.current,"left-side dismount returns to first person")
	if report!="":
		var f:=FileAccess.open(report,FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify({"version":1,"fps":15,"rest":rest,"frames":frames,"max_foot":max_foot,"max_hand":max_hand,"max_sole":max_sole,"pitch_range":pitch_max-pitch_min,"roll_range":roll_max-roll_min,"max_acc":max_acc,"bump":max_bump}));f.close()
	print("STAGE13_RIDER ",g.qa_checks-g.qa_fails,"/",g.qa_checks," frames=",frames.size()," rendered=",frame_index)
	await g.shutdown(g.qa_fails)

func mount_side(g:Node,side:float,label:String,record:bool)->void:
	var s:OutpostSnowmobile=g.cabin.sled
	var p:=s.global_position+s.global_basis.x*side*1.03
	p.y=g.cabin.surface.height_at(p.x,p.z)+.05
	g.player.position=p;g.player.eye.position=Vector3(0,1.30,0)
	var id:="mount_right" if side>0. else "mount"
	g.player.aim_at(g.cabin.targets[id].global_position)
	await physics_frame;g.player.aim_at(g.cabin.targets[id].global_position)
	g.check(g.ray_target()==id,label+" visible interaction from this side")
	g.check(g.resolve("place",id)=="gear_mount",label+" prerequisites")
	g.send_action("place")
	g.check(g.tx.active_id!=0,label+" actual mount transaction")
	for i in range(140):
		await physics_frame
		if g.departure.riding and i%4==0:sample_pose(g,label,record)
		if g.departure.riding and g.departure.mount_remaining<=0.:break
	await g.wait_idle()

func check_contacts(g:Node,label:String)->void:
	var s:OutpostSnowmobile=g.cabin.sled
	var b:NathanBodyVisual=g.body
	var hip:=s.to_local(b.skeleton.to_global(b.skeleton.get_bone_global_pose(b.bones.pelvis).origin))
	g.check(absf(hip.y-(RiderMotion.SEAT_TOP+RiderMotion.PELVIS_CLEARANCE))<.035,label+" pelvis seated on actual seat")
	g.check(maxf(b.foot_errors[0],b.foot_errors[1])<.015,label+" ankle reach")
	g.check(b.rider_contacts.R and b.rider_contacts.L,label+" hands both grip")
	print("CONTACT ",label," hip=",hip," foot=",b.foot_errors," arm=",g.departure.driver_arm_error)

func measure(g:Node)->void:
	var b:NathanBodyVisual=g.body
	var s:OutpostSnowmobile=g.cabin.sled
	max_foot=maxf(max_foot,maxf(b.foot_errors[0],b.foot_errors[1]))
	max_hand=maxf(max_hand,maxf(g.departure.driver_arm_error[0],g.departure.driver_arm_error[1]))
	for side in ["L","R"]:
		var pose:=b.skeleton.get_bone_global_pose(b.bones["foot_"+side])
		var rest_pose:Transform3D=b.rest_global["foot_"+side]
		var point:=Vector3(-.115 if side=="L" else .115,.023,0)
		var sole:=s.to_local(b.skeleton.to_global(pose*rest_pose.affine_inverse()*point))
		max_sole=maxf(max_sole,absf(sole.y-RiderMotion.BOARD_TOP))
	var m:RiderMotion=g.departure.rider_motion
	pitch_min=minf(pitch_min,m.pitch);pitch_max=maxf(pitch_max,m.pitch)
	roll_min=minf(roll_min,m.roll);roll_max=maxf(roll_max,m.roll)
	max_acc=maxf(max_acc,absf(m.longitudinal))
	max_bump=maxf(max_bump,absf(m.sprung))

func xform(t:Transform3D)->Array:return [[t.basis.x.x,t.basis.x.y,t.basis.x.z],[t.basis.y.x,t.basis.y.y,t.basis.y.z],[t.basis.z.x,t.basis.z.y,t.basis.z.z],[t.origin.x,t.origin.y,t.origin.z]]
func sample_pose(g:Node,label:String,record:bool)->void:
	var sk:Skeleton3D=g.body.skeleton
	var head:=sk.to_global(sk.get_bone_global_pose(g.body.bones.head).origin)
	if g.body.rider_head_visible and head.distance_to(g.cabin.sled.ride_camera.global_position)<.38:head_clips+=1
	var pose:Dictionary={}
	if label.begins_with("mount") and g.departure.mount_remaining>0.:
		if maxf(g.body.foot_errors[0],g.body.foot_errors[1])>max_mount_ankle_error:
			max_mount_ankle_error=maxf(g.body.foot_errors[0],g.body.foot_errors[1]);print("MOUNT_ERR ",label," t=",g.departure.rider_progress()," errors=",g.body.foot_errors," root=",g.body.position," origin=",g.departure.mount_stand)
		var t:float=g.departure.rider_progress()
		var far:="R" if g.departure.mount_side>0. else "L"
		var foot:Vector3=g.body.skeleton.get_bone_global_pose(g.body.bones["foot_"+far]).origin
		var v:Vector3=g.cabin.sled.to_local(g.body.skeleton.to_global(foot))
		if t>.56 and t<.78 and absf(v.x)<.26:
			min_swing_clearance=minf(min_swing_clearance,v.y-RiderMotion.BOOT_ANKLE_OFFSET-RiderMotion.SEAT_TOP)
	for k in g.body.bones:pose[k]=xform(sk.get_bone_global_pose(g.body.bones[k]))
	frames.append({"label":label,"body":xform(g.body.transform),"pose":pose,"speed":g.cabin.sled.speed_ms,"progress":g.departure.rider_progress()})
	if record and video_dir!="" and DisplayServer.get_name()!="headless":
		# The real viewport is drawn from the actual simulated scene.
		RenderingServer.force_draw(false,0.)
		var img:=root.get_texture().get_image()
		if img!=null and not img.is_empty():img.save_png(video_dir+"/frame_%05d.png"%frame_index);frame_index+=1
