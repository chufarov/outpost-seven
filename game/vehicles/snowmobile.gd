extends RigidBody3D
class_name OutpostSnowmobile
const Tuning=preload("res://vehicles/vehicle_tuning.gd")
const Dashboard=preload("res://vehicles/vehicle_dashboard.gd")
const Suspension=preload("res://vehicles/vehicle_suspension_visual.gd")
var tuning:SnowmobileTuning=Tuning.new()
var ignition:=false
var engine_on:=false
var tether:=false
var parking:=true
var reverse:=false
var headlamp_on:=false
var throttle_target:=0.0
var brake_target:=0.0
var steer_target:=0.0
var throttle:=0.0
var steer:=0.0
var contacts:=0
var track_contacts:=0
var speed_ms:=0.0
var forward_speed:=0.0
var compression:Array[float]=[0.,0.,0.,0.]
var contact_points:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var contact_normals:Array[Vector3]=[Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP]
var contact_valid:Array[bool]=[false,false,false,false]
var body_visual:Node3D
var ski_l:Node3D
var ski_r:Node3D
var bar:Node3D
var lamp:SpotLight3D
var headlamp_lens:StandardMaterial3D
var camera_pivot:Node3D
var ride_camera:Camera3D
var driver_lamp_anchor:Node3D
var track_inst:MultiMeshInstance3D
var track_phase:=0.0
const TRACK_RADIUS:=.176
const TRACK_FRONT:=-.10
const TRACK_BACK:=-1.15
const TRACK_SPAN:=TRACK_FRONT-TRACK_BACK
const TRACK_ARC:=PI*TRACK_RADIUS
const TRACK_LENGTH:=2.*TRACK_SPAN+2.*TRACK_ARC
var last_track_phase:=-1.0
var tractive_effort:=0.0
var engine_mix:=preload("res://audio/sled_engine_mix.gd").new()
var dashboard:Dashboard
var suspension_visual:Suspension
var audio:AudioStreamPlayer3D
var steering_sign:=-1.0
var visual_ready:=false
var drive_enabled:=true
var surface_grip:=1.0
const SENSORS=[Vector3(-.43,-.14,.90),Vector3(.43,-.14,.90),Vector3(0,-.17,-.28),Vector3(0,-.17,-1.03)]
func _ready()->void:
	mass=tuning.mass_kg;linear_damp=.12;angular_damp=1.1;can_sleep=false;collision_layer=8;collision_mask=1|8
	center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;center_of_mass=Vector3(0,-.09,-.13)
	var shape:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=Vector3(.78,.45,2.52);shape.shape=b;shape.position=Vector3(0,.01,0);add_child(shape)
	build_visuals()
func mesh_scene(path:String,p:Vector3)->Node3D:
	var packed:=load("res://assets/"+path+".glb") as PackedScene
	assert(packed!=null,"Missing NR700 visual "+path)
	var n:=packed.instantiate() as Node3D;n.name=path;add_child(n);n.position=p;return n
func find_mesh(n:Node)->MeshInstance3D:
	if n is MeshInstance3D:return n
	for c in n.get_children():
		var f:=find_mesh(c)
		if f!=null:return f
	return null
func build_visuals()->void:
	body_visual=mesh_scene("nr700_body_stage20",Vector3(0,-.55,0));ski_l=mesh_scene("nr700_ski_l_stage20",Vector3(-.42,-.35,.73));ski_r=mesh_scene("nr700_ski_r_stage20",Vector3(.42,-.35,.73));bar=mesh_scene("nr700_bar_stage20",Vector3(0,.49,.33))
	prepare_headlamp_lens()
	var source:PackedScene=load("res://assets/nr700_tread_stage20.glb");var temp:=source.instantiate();var m:Mesh=find_mesh(temp).mesh;temp.free();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=m;mm.instance_count=48;track_inst=MultiMeshInstance3D.new();track_inst.multimesh=mm;track_inst.position=Vector3(0,-.55,0);add_child(track_inst)
	lamp=SpotLight3D.new();lamp.position=Vector3(0,.17,1.3);lamp.rotation.y=PI;lamp.light_color=Color(.87,.94,1);lamp.light_energy=4.5;lamp.spot_range=46;lamp.spot_angle=28;lamp.spot_attenuation=1.5;lamp.shadow_enabled=false;lamp.visible=false;add_child(lamp)
	camera_pivot=Node3D.new();camera_pivot.name="DriverEye";camera_pivot.position=Vector3(0,1.15,-.35);camera_pivot.rotation.y=PI;add_child(camera_pivot)
	ride_camera=Camera3D.new();ride_camera.keep_aspect=Camera3D.KEEP_WIDTH;ride_camera.fov=116;ride_camera.near=.04;ride_camera.far=750;ride_camera.rotation.x=-.56;camera_pivot.add_child(ride_camera);ride_camera.current=false
	driver_lamp_anchor=Node3D.new();driver_lamp_anchor.name="DriverLampAnchor";driver_lamp_anchor.position=Vector3(0,1.08,-.32);driver_lamp_anchor.rotation=Vector3(-.14,PI,0);add_child(driver_lamp_anchor)
	audio=engine_mix.setup(self);visual_ready=true
	dashboard=Dashboard.new();add_child(dashboard)
	suspension_visual=Suspension.new();suspension_visual.name="SuspensionVisual";add_child(suspension_visual);suspension_visual.update_from_skis(ski_l,ski_r,true)
	update_track()
func set_commands(gas:float,brake:float,turn:float)->void:
	throttle_target=clampf(gas,0,1);brake_target=clampf(brake,0,1);steer_target=clampf(turn,-1,1)
func safe_stop()->void:
	throttle_target=0;brake_target=1;steer_target=0
	if speed_ms<.65:parking=true
func set_reverse(on:bool)->bool:
	if speed_ms>.45:return false
	reverse=on;return true
func set_ignition(on:bool)->void:
	ignition=on
	if not on:engine_on=false;throttle_target=0
func start_engine()->bool:
	if not ignition or not tether or not parking or engine_on:return false
	engine_on=true;return true
func prepare_headlamp_lens()->void:
	var m:=find_mesh(body_visual)
	if m==null:return
	for i in range(m.mesh.get_surface_count()):
		var mat:=m.get_active_material(i) as StandardMaterial3D
		if mat!=null and "clear optic" in mat.resource_name.to_lower():
			headlamp_lens=mat.duplicate() as StandardMaterial3D
			headlamp_lens.emission=Color(.80,.91,1.)
			headlamp_lens.emission_energy_multiplier=1.35
			headlamp_lens.emission_enabled=false
			m.set_surface_override_material(i,headlamp_lens)
			break
func set_lamp(on:bool)->void:
	headlamp_on=on
	if is_instance_valid(lamp):lamp.visible=on
	if is_instance_valid(headlamp_lens):headlamp_lens.emission_enabled=on
func _integrate_forces(s:PhysicsDirectBodyState3D)->void:
	var dt:=s.step;var basis:=s.transform.basis;var origin:=s.transform.origin
	var up:=basis.y.normalized();var down:=-up;var forward:=basis.z.normalized()
	var velocity:=s.linear_velocity;speed_ms=Vector2(velocity.x,velocity.z).length();forward_speed=velocity.dot(forward)
	throttle=move_toward(throttle,throttle_target if engine_on and not parking and drive_enabled else 0.0,dt*1.9)
	steer=move_toward(steer,steer_target if drive_enabled else 0.0,dt*3.2)
	tractive_effort=0.
	contacts=0;track_contacts=0;var normal_sum:=Vector3.ZERO;var support_sum:=0.0
	for i in range(SENSORS.size()):
		var local:Vector3=SENSORS[i];var offset:=basis*local;var start:=origin+offset
		var query:=PhysicsRayQueryParameters3D.create(start,start+down*(tuning.spring_rest_m+.10),1,[get_rid()]);query.hit_from_inside=false
		var hit:=get_world_3d().direct_space_state.intersect_ray(query);contact_valid[i]=false;compression[i]=0.
		if hit.is_empty():continue
		var point:Vector3=hit.position;var normal:Vector3=hit.normal.normalized();if normal.dot(Vector3.UP)<.25:continue
		var dist:=start.distance_to(point);var compressed:=maxf(0.,tuning.spring_rest_m-dist)
		var r:=point-origin;var pv:=velocity+s.angular_velocity.cross(r)
		var normal_speed:=pv.dot(normal);var force:=clampf(tuning.spring_strength*compressed-tuning.spring_damping*normal_speed,0,tuning.max_support_force)
		if force<.1:continue
		compression[i]=compressed;contact_valid[i]=true;contact_points[i]=point;contact_normals[i]=normal;contacts+=1;if i>=2:track_contacts+=1
		normal_sum+=normal;support_sum+=force;s.apply_force(normal*force,r)
		# Ski slip side reaction, track slip side reaction; never steer by rotating transform.
		var tangent:Vector3=forward.slide(normal).normalized()
		if i<2:tangent=tangent.rotated(normal,steer*tuning.steering_limit*lerpf(1.,.52,clampf(speed_ms/tuning.max_speed,0,1)))
		var lateral:=normal.cross(tangent).normalized();var side_speed:=pv.dot(lateral)
		var grip:=tuning.ski_lateral_grip if i<2 else tuning.track_lateral_grip
		var lateral_f:=clampf(-side_speed*grip*surface_grip,-force*.9*surface_grip,force*.9*surface_grip)
		s.apply_force(lateral*lateral_f,r)
	if contacts>0:
		var average_normal:=normal_sum.normalized();var travel:=forward.slide(average_normal).normalized();var sign_drive:float=-1.0 if reverse else 1.0
		var speed_limit:=tuning.reverse_speed if reverse else tuning.max_speed
		var along:=velocity.dot(travel)*sign_drive
		if track_contacts>0 and throttle>0 and along<speed_limit:
			var pwr:=clampf((speed_limit-along)/2.0,0.0,1.0);tractive_effort=throttle*pwr*surface_grip;s.apply_central_force(travel*sign_drive*tuning.drive_force*throttle*pwr*surface_grip)
		var planar:=velocity.slide(average_normal);var sp:=planar.length()
		if sp>.015:
			var braking:=tuning.braking_force*(1.0 if parking else brake_target)
			var resist:=tuning.rolling_resistance+sp*(12.0+(1-surface_grip)*95.)
			var mag:=minf(braking+resist,mass*sp/maxf(dt,.001));s.apply_central_force(-planar.normalized()*mag)
		# Mild stabilizer acts as torque, no position/orientation corrections.
		var error:=up.cross(average_normal);var roll_pitch:=s.angular_velocity-s.angular_velocity.project(average_normal)
		s.apply_torque(error*tuning.balance_torque-roll_pitch*tuning.balance_damping)
		if absf(steer)>.01 and absf(forward_speed)>.35:
			var steer_assist:=steer*signf(forward_speed)*minf(absf(forward_speed),5.)*70.;s.apply_torque(average_normal*steer_assist)
		if parking and sp<.10:
			# Static parking friction counters downhill gravity tangential component.
			var g:=Vector3.DOWN*9.8; s.apply_central_force(-g.slide(average_normal)*mass)
			s.apply_torque(-s.angular_velocity*120.)
func _physics_process(dt:float)->void:
	if is_instance_valid(dashboard) and not freeze:dashboard.integrate_distance(speed_ms,dt)
func _process(dt:float)->void:
	if not visual_ready:return
	var steer_angle:=steer*tuning.steering_limit;ski_l.rotation.y=steer_angle;ski_r.rotation.y=steer_angle;bar.rotation.y=steer_angle*.7
	ski_l.position.y=-.35+compression[0]-.10;ski_r.position.y=-.35+compression[1]-.10
	if is_instance_valid(suspension_visual):suspension_visual.update_from_skis(ski_l,ski_r)
	# Follow measured longitudinal travel; a real closed-loop circumference
	# prevents the 3m wrap from teleporting the visible tread.
	track_phase=fposmod(track_phase+forward_speed*dt,TRACK_LENGTH);update_track()
	if is_instance_valid(dashboard):dashboard.tick(dt,self)
	engine_mix.tick(dt,engine_on,throttle,forward_speed/tuning.max_speed,tractive_effort)
func track_pose_at(distance:float)->Transform3D:
	var d:=fposmod(distance,TRACK_LENGTH)
	var p:=Vector3.ZERO;var angle:=0.0
	if d<TRACK_SPAN:
		p=Vector3(0,.22-TRACK_RADIUS,TRACK_BACK+d)
	elif d<TRACK_SPAN+TRACK_ARC:
		var theta:=(d-TRACK_SPAN)/TRACK_RADIUS-PI/2.
		p=Vector3(0,.22+TRACK_RADIUS*sin(theta),TRACK_FRONT+TRACK_RADIUS*cos(theta))
		angle=-(theta+PI/2.)
	elif d<2.*TRACK_SPAN+TRACK_ARC:
		p=Vector3(0,.22+TRACK_RADIUS,TRACK_FRONT-(d-TRACK_SPAN-TRACK_ARC));angle=PI
	else:
		var theta:=(d-2.*TRACK_SPAN-TRACK_ARC)/TRACK_RADIUS+PI/2.
		p=Vector3(0,.22+TRACK_RADIUS*sin(theta),TRACK_BACK+TRACK_RADIUS*cos(theta))
		angle=-(theta+PI/2.)
	return Transform3D(Basis(Vector3.RIGHT,angle),p)
func update_track()->void:
	if not is_instance_valid(track_inst):return
	var phase:=fposmod(track_phase,TRACK_LENGTH)
	if last_track_phase>=0. and absf(phase-last_track_phase)<.00025:return
	last_track_phase=phase
	var mm:=track_inst.multimesh
	for i in range(mm.instance_count):
		mm.set_instance_transform(i,track_pose_at(float(i)/mm.instance_count*TRACK_LENGTH+phase))
func snapshot()->Dictionary:
	return {"version":1,"position":[position.x,position.y,position.z],"yaw":rotation.y,"ignition":ignition,"engine":false,"parking":true,"tether":false,"reverse":false,"headlamp":headlamp_on,"odometer_m":dashboard.odometer_m if is_instance_valid(dashboard) else 0.}
func restore(data:Dictionary)->bool:
	if int(data.get("version",0))!=1 or not data.get("position") is Array:return false
	var p:Array=data.position;if p.size()!=3:return false
	for v in p:if not (v is float or v is int) or not is_finite(float(v)) or absf(float(v))>1500:return false
	var distance:Variant=data.get("odometer_m",0.)
	if not (distance is float or distance is int) or not is_finite(float(distance)) or float(distance)<0.:return false
	if is_instance_valid(dashboard):dashboard.restore_distance(float(distance))
	freeze=true;position=Vector3(p[0],p[1],p[2]);rotation=Vector3(0,float(data.get("yaw",0)),0);linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO;ignition=false;engine_on=false;tether=false;parking=true;reverse=false;set_lamp(bool(data.get("headlamp",false)));freeze=false;return true
