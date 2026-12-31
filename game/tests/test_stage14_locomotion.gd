extends SceneTree
# Actual character movement and real world floor queries. Optional third-person QA observer only.
var max_stance_error:=0.
var max_stance_slip:=0.
var stance_samples:=0
var contacts:=0
var previous_ids:Array[int]=[-1,-1]
var previous_actual:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var samples:Array=[]
var video_dir:=""
var frame_index:=0
var observer:Camera3D
var phase:=""
func _initialize()->void:call_deferred("run")
func run()->void:
	var report:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--video-dir="):video_dir=arg.trim_prefix("--video-dir=")
		if arg.begins_with("--pose-report="):report=arg.trim_prefix("--pose-report=")
	if video_dir!="":
		DirAccess.make_dir_recursive_absolute(video_dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage14_locomotion_qa.json"
	await g.qa_direct("stand","")
	if "--winter" in OS.get_cmdline_user_args():
		for id in OutpostEquipment.WEAR:
			await g.qa_at(id,"interact","gear_pick")
			if g.departure.gear.held!=id:continue
			await g.qa_direct("primary","")
			await g.qa_direct("interact","")
	# Place the test player on actual road, not a synthetic flat plane.
	var p:=g.cabin.surface.position_at(45.) as Vector3
	p.y=g.cabin.surface.height_at(p.x,p.z)+.035;g.player.position=p;g.player.rotation.y=0.;g.player.reset_view()
	for i in range(100):await physics_frame
	g.check(g.body.locomotion.initialized and g.player.is_on_floor(),"world-grounded feet initialized")
	# One simulated minute in idle; no forced foot drift.
	phase="idle"
	var a:Vector3=g.body.locomotion.feet[0].ground
	var b:Vector3=g.body.locomotion.feet[1].ground
	for i in range(3600):
		await physics_frame
		if i%30==0:measure(g)
	print("IDLE_DIFF ",g.body.locomotion.feet[0].ground.distance_to(a)," ",g.body.locomotion.feet[1].ground.distance_to(b)," start=",a," final=",g.body.locomotion.feet[0].ground," pose=",g.player.global_position)
	g.check(g.body.locomotion.feet[0].ground.distance_to(a)<.03 and g.body.locomotion.feet[1].ground.distance_to(b)<.03,"one minute idle stable support")
	if video_dir!="":
		observer=Camera3D.new();observer.name="Locomotion_QA_Observer";observer.fov=60.;observer.near=.04;observer.far=750.;g.add_child(observer);observer.current=true
		for i in range(60):
			await physics_frame
			if i%4==0:sample_pose(g,true)
	for row in [["forward"],["back"],["left"],["right"],["forward","left"],["forward","right"]]:
		phase=str(row)
		var prev:Vector3=g.player.global_position
		for key in row:Input.action_press(key)
		for i in range(90):
			await physics_frame;measure(g)
			if i%4==0:sample_pose(g,true)
		for key in row:Input.action_release(key)
		g.check(g.player.global_position.distance_to(prev)>.5,phase+" actual movement")
		for i in range(25):await physics_frame;measure(g)
	# sprint and crouch
	phase="sprint"
	Input.action_press("forward");Input.action_press("run")
	for i in range(80):
		await physics_frame;measure(g)
		if i%4==0:sample_pose(g,true)
	Input.action_release("forward");Input.action_release("run")
	for i in range(35):await physics_frame;measure(g)
	phase="crouch"
	Input.action_press("forward");Input.action_press("crouch")
	for i in range(65):
		await physics_frame;measure(g)
		if i%4==0:sample_pose(g,true)
	Input.action_release("forward");Input.action_release("crouch")
	for i in range(45):await physics_frame;measure(g)
	# Ten repeated start/stop cycles with true physical acceleration and braking.
	phase="start_stop"
	for cycle in range(10):
		Input.action_press("forward")
		for i in range(28):await physics_frame;measure(g)
		Input.action_release("forward")
		for i in range(26):await physics_frame;measure(g)
		g.check(g.player.actual_horizontal<.1,"stop "+str(cycle))
	# Rotate 45, 90, 180 degrees in place.
	phase="turn"
	var first_plant:int=g.body.locomotion.feet[0].plant_id+g.body.locomotion.feet[1].plant_id
	for angle in [PI/4.,PI/2.,PI]:
		g.player.rotation.y+=angle
		for i in range(60):
			await physics_frame;measure(g)
			if i%4==0:sample_pose(g,true)
	g.check(g.body.locomotion.feet[0].plant_id+g.body.locomotion.feet[1].plant_id>first_plant,"in-place turns generate actual steps")
	# Actual three-step cabin porch (world colliders), not a demonstration mesh.
	phase="cabin_steps"
	var start:=Vector3(6.75,g.cabin.surface.height_at(6.75,.55)+.05,.55)
	g.player.position=start;g.player.rotation.y=PI/2.;g.player.reset_view()
	for i in range(60):await physics_frame
	var start_y:float=g.player.global_position.y
	Input.action_press("forward")
	for i in range(78):
		await physics_frame;measure(g)
		if i%4==0:sample_pose(g,true)
	Input.action_release("forward")
	for i in range(30):await physics_frame;measure(g)
	print("PORCH start=",start," settled_y=",start_y," end=",g.player.global_position)
	g.check(g.player.global_position.x<6.0 and g.player.global_position.y>start_y+.10,"actual porch steps traversed")
	g.check(contacts>15,"repeated independent foot contacts")
	g.check(g.cabin.footprints.records.size()>0,"snow prints on actual foot contacts")
	print("LOCOMOTION_METRICS samples=",stance_samples," max_target_error=",max_stance_error," max_stance_slip=",max_stance_slip," contacts=",contacts," prints=",g.cabin.footprints.records.size()," rays=",g.body.locomotion.query_count)
	g.check(max_stance_error<.03,"stance foot target error within 3 cm worst case")
	g.check(max_stance_slip<.03,"stance foot remains fixed across frame sequence")
	if report!="":
		var file:=FileAccess.open(report,FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify({"version":1,"fps":15,"rest":rest_dict(g),"frames":samples,"stance_samples":stance_samples,"max_stance_error":max_stance_error,"max_stance_slip":max_stance_slip,"contacts":contacts}));file.close()
	print("STAGE14_LOCOMOTION ",g.qa_checks-g.qa_fails,"/",g.qa_checks," rendered=",frame_index," pose_frames=",samples.size())
	await g.shutdown(g.qa_fails)

func measure(g:Node)->void:
	var b:NathanBodyVisual=g.body
	if not b.locomotion.initialized:return
	for i in range(2):
		var f:=b.locomotion.feet[i];var side:="L" if i==0 else "R"
		var actual:=b.skeleton.to_global(b.skeleton.get_bone_global_pose(b.bones["foot_"+side]).origin)
		if previous_ids[i]!=f.plant_id:
			if previous_ids[i]>=0:contacts+=1
			previous_ids[i]=f.plant_id;previous_actual[i]=actual
		if f.swing:continue
		stance_samples+=1
		var e:=actual.distance_to(f.ankle)
		if e>max_stance_error:
			max_stance_error=e
			print("STANCE_MAX ",phase," side=",side," error=",e," pos=",g.player.global_position," speed=",b.locomotion.speed," anchor=",f.ankle," nominal=",b.locomotion.nominal(b,i)," hip=",b.skeleton.to_global(b.skeleton.get_bone_global_pose(b.bones["thigh_"+side]).origin)," drop=",b.locomotion.pelvis_drop," swing=",b.locomotion.swing_index)
		max_stance_slip=maxf(max_stance_slip,actual.distance_to(previous_actual[i]))
		previous_actual[i]=actual

func xform(t:Transform3D)->Array:return [[t.basis.x.x,t.basis.x.y,t.basis.x.z],[t.basis.y.x,t.basis.y.y,t.basis.y.z],[t.basis.z.x,t.basis.z.y,t.basis.z.z],[t.origin.x,t.origin.y,t.origin.z]]
func rest_dict(g:Node)->Dictionary:
	var d:Dictionary={}
	for k in g.body.rest_global:d[k]=xform(g.body.rest_global[k])
	return d
func sample_pose(g:Node,record:bool)->void:
	var sk:Skeleton3D=g.body.skeleton
	var pose:Dictionary={}
	for k in g.body.bones:pose[k]=xform(sk.get_bone_global_pose(g.body.bones[k]))
	samples.append({"label":phase,"body":xform(g.body.global_transform),"pose":pose,"speed":g.player.actual_horizontal})
	if record and video_dir!="" and DisplayServer.get_name()!="headless":
		# QA observer of the actual game body, never the default player camera.
		var pos:Vector3=g.body.global_position
		var forward:Vector3=-g.body.global_basis.z
		observer.global_position=pos+g.body.global_basis.x*2.25-forward*1.45+Vector3.UP*1.45
		observer.look_at(pos+Vector3.UP*.95)
		g.body.set_rider_head_visible(true)
		if is_instance_valid(g.headlamp.model):g.headlamp.model.visible=g.headlamp.mounted
		for mesh in g.body.groups:
			if String(mesh.name).begins_with("ShadowHead"):mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		RenderingServer.force_draw(false,0.)
		if frame_index==0:RenderingServer.force_draw(false,0.)
		var img:=root.get_texture().get_image()
		if img!=null and not img.is_empty():img.save_png(video_dir+"/frame_%05d.png"%frame_index);frame_index+=1
