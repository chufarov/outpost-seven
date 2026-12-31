extends CharacterBody3D
class_name OutpostPlayer

# Metres/seconds. Eye remains the existing interaction/save anchor;
# only this controller composes Camera3D's presentation offsets.
const STAND_HEIGHT:=1.85
const CROUCH_HEIGHT:=1.16
const EYE_STAND:=1.735
const EYE_FORWARD:=-.16
const EYE_CROUCH:=1.07
const RADIUS:=.24
const STEP_HEIGHT:=.30
const LOOK_UP:=deg_to_rad(85.)
const LOOK_DOWN:=deg_to_rad(88.)
const SETTINGS_PATH:="user://camera_controls.cfg"
var camera:Camera3D
var eye:Node3D
var capsule:CapsuleShape3D
var capsule_node:CollisionShape3D
var clearance_shape:=CapsuleShape3D.new()
var active:=false
var look_enabled:=true
var sensitivity:=.0022
var sensitivity_y:=.0022
var invert_y:=false
var look_mode:=0
var horizontal_fov:=88.
var bob_strength:=.55
var dynamic_fov:=true
var alt_return:=12.
var free_yaw:=0.
var free_look:=false
var alt_latched:=false
var alt_pitch_origin:=0.
var alt_pitch_return:=false
var pending_look:=Vector2.ZERO
var crouched:=false
var stance_height:=STAND_HEIGHT
var walking_distance:=0.
var walk_phase:=0.
var pose_bob:=Vector3.ZERO
var step_offset:=0.
var last_floor:=false
var last_velocity:=Vector3.ZERO
var slow_speed:=.8
var walk_speed:=1.5
var fast_speed:=2.05
var run_speed:=3.7
var crouch_speed:=.8
var surface_factor:=1.
var carry_factor:=1.
var render_enabled:=true
var breathing_phase:=0.
var actual_horizontal:=0.
var last_step_height:=0.
var fov_current:=88.
var qa_no_camera_effects:=false
var camera_radius:=.035
var kneeling:=false
var step_requested:=false
var transition_remaining:=0.
var transition_duration:=0.
var transition_from:=Transform3D.IDENTITY

static func register_input()->void:
	for pair in [["forward",KEY_W],["back",KEY_S],["left",KEY_A],["right",KEY_D],["run",KEY_SHIFT],["crouch",KEY_CTRL],["stand",KEY_SPACE],["interact",KEY_E],["place",KEY_F],["radio",KEY_R],["map",KEY_M],["cancel",KEY_BACKSPACE],["save",KEY_F5],["load_save",KEY_F9],["pause",KEY_ESCAPE],["freelook",KEY_ALT],["slow_walk",KEY_CAPSLOCK],["fast_walk",KEY_C],["kneel",KEY_Z]]:
		var action:String=pair[0]
		if not InputMap.has_action(action):InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			var key:=InputEventKey.new();key.physical_keycode=pair[1];InputMap.action_add_event(action,key)
	for pair in [["primary",MOUSE_BUTTON_LEFT],["secondary",MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):InputMap.add_action(pair[0])
		if InputMap.action_get_events(pair[0]).is_empty():
			var button:=InputEventMouseButton.new();button.button_index=pair[1];InputMap.action_add_event(pair[0],button)

func _ready()->void:
	register_input()
	capsule=CapsuleShape3D.new();capsule.height=STAND_HEIGHT;capsule.radius=RADIUS
	capsule_node=CollisionShape3D.new();capsule_node.name="BodyCapsule";capsule_node.shape=capsule;capsule_node.position.y=STAND_HEIGHT*.5;add_child(capsule_node)
	clearance_shape.radius=RADIUS;clearance_shape.height=STAND_HEIGHT
	collision_layer=4;collision_mask=1|8;floor_snap_length=.32;floor_stop_on_slope=true;floor_constant_speed=true
	eye=Node3D.new();eye.name="Eye";add_child(eye);eye.position=Vector3(0,EYE_STAND,0)
	camera=Camera3D.new();camera.name="FirstPerson";camera.keep_aspect=Camera3D.KEEP_WIDTH;camera.fov=horizontal_fov;camera.near=.04;camera.far=750;eye.add_child(camera);camera.current=true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qa") or a.begins_with("--capture") or a=="--benchmark-preview":qa_no_camera_effects=true
	if not qa_no_camera_effects:load_settings()
	Input.use_accumulated_input=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func load_settings()->void:
	var cfg:=ConfigFile.new()
	if cfg.load(SETTINGS_PATH)!=OK:return
	sensitivity=clampf(float(cfg.get_value("look","x",sensitivity)),.0005,.008)
	sensitivity_y=clampf(float(cfg.get_value("look","y",sensitivity_y)),.0005,.008)
	invert_y=bool(cfg.get_value("look","invert",false))
	look_mode=clampi(int(cfg.get_value("look","mode",0)),0,2)
	horizontal_fov=clampf(float(cfg.get_value("look","fov",88.)),65.,110.)
	bob_strength=clampf(float(cfg.get_value("look","bob",.55)),0.,1.)
	dynamic_fov=bool(cfg.get_value("look","dynamic_fov",true))
	alt_return=clampf(float(cfg.get_value("look","return",12.)),3.,30.)
	fov_current=horizontal_fov;camera.fov=horizontal_fov

func save_settings()->void:
	var cfg:=ConfigFile.new()
	var data={"x":sensitivity,"y":sensitivity_y,"invert":invert_y,"mode":look_mode,"fov":horizontal_fov,"bob":bob_strength,"dynamic_fov":dynamic_fov,"return":alt_return}
	for setting in data:
		cfg.set_value("look",setting,data[setting])
	cfg.save(SETTINGS_PATH)

func reset_view()->void:
	transition_remaining=0.;transition_duration=0.
	free_yaw=0.;free_look=false;alt_latched=false;alt_pitch_return=false;pending_look=Vector2.ZERO;eye.rotation.y=0.;camera.position=Vector3.ZERO;camera.rotation=Vector3.ZERO;pose_bob=Vector3.ZERO;step_offset=0.
	if active:eye.position=Vector3(0,EYE_STAND if not crouched else EYE_CROUCH,EYE_FORWARD)

func begin_transition(previous:Transform3D,seconds:float)->void:
	transition_from=eye.global_transform.affine_inverse()*previous;transition_remaining=seconds;transition_duration=seconds;camera.transform=transition_from
func pose_transition(dt:float,target:Vector3)->void:
	if transition_remaining<=0.:camera.position=target;camera.rotation=Vector3.ZERO;return
	transition_remaining=maxf(transition_remaining-dt,0.)
	var t:=1.-transition_remaining/maxf(transition_duration,.001);var ease:=t*t*(3.-2.*t)
	var b:=transition_from.basis.orthonormalized().get_rotation_quaternion().slerp(Quaternion.IDENTITY,ease)
	var origin:=transition_from.origin.lerp(target,ease);origin.y+=sin(t*PI)*.035
	camera.transform=Transform3D(Basis(b),origin)
func request_step()->void:step_requested=true
func look_delta(relative_pixels:Vector2,alt:bool=false)->void:
	if alt and not alt_latched:
		alt_latched=true;alt_pitch_origin=eye.rotation.x;alt_pitch_return=false
	if not alt:alt_pitch_return=false
	var motion:=Vector2(-relative_pixels.x*sensitivity,-relative_pixels.y*sensitivity_y*(-1. if invert_y else 1.))
	if look_mode==0:apply_look(motion,alt)
	else:pending_look+=motion

func apply_look(motion:Vector2,alt:bool)->void:
	if alt and active:
		free_yaw=clampf(free_yaw+motion.x,-PI,PI);eye.rotation.y=free_yaw
	else:
		var old_eye:=eye.global_position
		rotation.y=wrapf(rotation.y+motion.x,-PI,PI)
		if not active:eye.global_position=old_eye
	eye.rotation.x=clampf(eye.rotation.x+motion.y,-LOOK_DOWN,LOOK_UP)

func _unhandled_input(event:InputEvent)->void:
	if not look_enabled or transition_remaining>0. or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return
	if event is InputEventMouseMotion:
		look_delta(event.screen_relative,Input.is_action_pressed("freelook"))
	if active and event.is_action_pressed("kneel"):kneeling=not kneeling

func _process(dt:float)->void:
	if not look_enabled:
		pending_look=Vector2.ZERO;return
	free_look=Input.is_action_pressed("freelook") and active
	if pending_look!=Vector2.ZERO:
		var response:=23. if look_mode==1 else 9.
		var part:=pending_look*(1.-exp(-response*dt))
		if pending_look.length()<.0001:part=pending_look
		pending_look-=part;apply_look(part,free_look)
	if alt_latched and not free_look:
		alt_latched=false;alt_pitch_return=true
	if alt_pitch_return:
		eye.rotation.x=lerpf(eye.rotation.x,alt_pitch_origin,1.-exp(-alt_return*dt))
		if absf(eye.rotation.x-alt_pitch_origin)<.0001:alt_pitch_return=false
	if not free_look and absf(free_yaw)>.00001:
		free_yaw=lerpf(free_yaw,0.,1.-exp(-alt_return*dt))
		if absf(free_yaw)<.0001:free_yaw=0.
		eye.rotation.y=free_yaw
	if qa_no_camera_effects:pose_transition(dt,Vector3.ZERO);return
	breathing_phase=fposmod(breathing_phase+dt*1.35,TAU)
	var motion:=clampf(actual_horizontal/3.7,0.,1.)
	var amplitude:=clampf(actual_horizontal/1.5,0.,2.)
	var bob:=Vector3(sin(walk_phase)*.005*amplitude,cos(walk_phase*2.)*.008*amplitude,0.) if active else Vector3.ZERO
	bob.y+=sin(breathing_phase)*.001
	pose_bob=pose_bob.lerp(bob*bob_strength,1.-exp(-16.*dt))
	step_offset=lerpf(step_offset,0.,1.-exp(-12.*dt))
	pose_transition(dt,Vector3(pose_bob.x,0,pose_bob.z)+eye.global_basis.inverse()*Vector3.UP*(pose_bob.y+step_offset*bob_strength))
	var goal:=horizontal_fov+(3.*motion if dynamic_fov and active and Input.is_action_pressed("run") else 0.)
	fov_current=lerpf(fov_current,goal,1.-exp(-9.*dt));camera.fov=fov_current

func restore_stance(height:float,on_knee:bool)->void:
	stance_height=clampf(height,CROUCH_HEIGHT,STAND_HEIGHT)
	if not can_fit(stance_height,global_position):stance_height=CROUCH_HEIGHT
	capsule.height=stance_height;capsule_node.position.y=stance_height*.5;crouched=stance_height<STAND_HEIGHT-.035;kneeling=on_knee and crouched
	if active:eye.position=Vector3(0,lerpf(EYE_CROUCH,EYE_STAND,(stance_height-CROUCH_HEIGHT)/(STAND_HEIGHT-CROUCH_HEIGHT)),EYE_FORWARD)
func can_fit(height:float,feet:Vector3)->bool:
	if not is_inside_tree():return false
	clearance_shape.height=height
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=clearance_shape;query.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*(height*.5+.025));query.collision_mask=1|8;query.exclude=[get_rid()];query.margin=.002
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func update_stance(dt:float,wants_crouch:bool)->void:
	var target:=CROUCH_HEIGHT if wants_crouch else STAND_HEIGHT
	if target>stance_height and not can_fit(move_toward(stance_height,target,2.1*dt),global_position):target=stance_height
	stance_height=move_toward(stance_height,target,2.1*dt)
	capsule.height=stance_height;capsule_node.position.y=stance_height*.5
	crouched=stance_height<STAND_HEIGHT-.035
	var height:=lerpf(EYE_CROUCH,EYE_STAND,(stance_height-CROUCH_HEIGHT)/(STAND_HEIGHT-CROUCH_HEIGHT))
	eye.position.y=move_toward(eye.position.y,height,2.5*dt)
	eye.position.z=move_toward(eye.position.z,EYE_FORWARD,2.5*dt)

func move_speed(d:Vector2,crouch:bool,sprint:bool,fast:bool,slow:bool)->float:
	var speed:=crouch_speed if crouch else run_speed if sprint else fast_speed if fast else slow_speed if slow else walk_speed
	var forward_factor:=.72 if d.y>.05 else 1.
	var side_factor:=lerpf(1.,.84,absf(d.x))
	return speed*forward_factor*side_factor*surface_factor*carry_factor

func try_step(motion:Vector3,limit:=STEP_HEIGHT)->bool:
	last_step_height=0.
	if motion.length_squared()<.000001 or not is_on_floor():return false
	var wall:=KinematicCollision3D.new()
	if not test_move(global_transform,motion,wall) or wall.get_normal().y>.45:return false
	# Narrow consecutive stair treads need a shorter forward probe and a tiny
	# clearance margin. Actual permitted climb height remains unchanged.
	var direction:=motion.normalized()
	for clearance in [limit,limit+.04]:
		var up:=Vector3.UP*float(clearance)
		if test_move(global_transform,up):continue
		var raised:=global_transform.translated(up)
		for distance in [maxf(motion.length(),.16),maxf(motion.length(),.24),maxf(motion.length(),RADIUS+.075)]:
			var probe:=direction*float(distance)
			if test_move(raised,probe):continue
			var top:=raised.translated(probe)
			var landing:=KinematicCollision3D.new()
			if not test_move(top,-Vector3.UP*(float(clearance)+.06),landing):continue
			if landing.get_normal().y<cos(floor_max_angle):continue
			var goal:=top.origin+landing.get_travel()
			var lift:=goal.y-global_position.y
			if lift<.035 or lift>limit+.005 or not can_fit(stance_height,goal+Vector3.UP*.012):continue
			global_position.y+=lift+.012
			step_offset=clampf(step_offset-lift,-.32,.32)
			last_step_height=lift
			return true
	return false

func _physics_process(dt:float)->void:
	if not active or transition_remaining>0.:
		velocity=Vector3.ZERO;actual_horizontal=0.;walk_phase=0.;return
	if not is_on_floor():velocity.y-=9.8*dt
	else:velocity.y=-.10
	var d:=Input.get_vector("left","right","forward","back")
	update_stance(dt,Input.is_action_pressed("crouch") or kneeling)
	var dir:=transform.basis*Vector3(d.x,0,d.y)
	var s:=move_speed(d,crouched,Input.is_action_pressed("run"),Input.is_action_pressed("fast_walk"),Input.is_action_pressed("slow_walk"))
	var accel:=9. if d.length_squared()>.01 else 13.
	velocity.x=move_toward(velocity.x,dir.x*s,accel*dt);velocity.z=move_toward(velocity.z,dir.z*s,accel*dt)
	var pre:=global_position
	var floor_before:=is_on_floor()
	var prior_y:=velocity.y
	if step_requested:
		step_requested=false
		var manual:=dir if dir.length_squared()>.02 else -global_basis.z
		if try_step(manual*.16,.45):
			velocity.x=manual.x*1.1;velocity.z=manual.z*1.1
	else:try_step(Vector3(velocity.x,0.,velocity.z)*dt)
	move_and_slide()
	var traveled:=Vector2(global_position.x-pre.x,global_position.z-pre.z).length()
	actual_horizontal=traveled/maxf(dt,.0001)
	walking_distance+=traveled;walk_phase=fposmod(walk_phase+traveled*TAU/1.15,TAU)
	var dy:=global_position.y-pre.y
	if last_step_height<=0. and floor_before and is_on_floor() and absf(dy)>.045 and absf(dy)<.35:step_offset=clampf(step_offset-dy,-.32,.32)
	if not floor_before and is_on_floor() and prior_y<-.6:step_offset=clampf(step_offset+prior_y*.009,-.08,.08)
	last_floor=is_on_floor();last_velocity=velocity

func aim_at(world:Vector3)->void:
	var old_eye:=eye.global_position
	free_yaw=0.;eye.rotation.y=0.;pending_look=Vector2.ZERO;camera.position=Vector3.ZERO;camera.rotation=Vector3.ZERO
	var diff:=world-camera.global_position
	rotation.y=atan2(-diff.x,-diff.z)
	if not active:eye.global_position=old_eye
	diff=world-camera.global_position
	eye.rotation.x=atan2(diff.y,Vector2(diff.x,diff.z).length())
