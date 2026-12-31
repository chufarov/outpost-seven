extends RefCounted
## Choreography only. The mission owns input, time and saves. No timers,
## independent processing, player movement or duplicated patient actor here.
const DRIVE:=17.0
const FOOT:=18.7
const ARRIVED:=24.0
const LIFT:=3.2
const CARRY:=5.0
const LOWER:=11.2
const LOADED:=12.5
const REMOUNT:=16.5
const LEAVE:=18.0
const GONE:=43.0
var vehicle:Node3D
var people:Array[NathanBodyVisual]
var lee:Node3D
var cover:MeshInstance3D
var surface:ValleySurface
var shore:Vector3
var meeting:Vector3
var incoming:=Curve3D.new()
var outgoing:=Curve3D.new()
var bay:Transform3D
var exit_point:=Vector3.ZERO
var feet:Array[Vector3]=[]
var posts:Array[Vector3]=[]
var prev_dist:=-1.0
var last_after:=-1.0
var last_arrival:=-2.0
var shell:AnimatableBody3D
var pelvis_heights:Array[float]=[]
var finished:=false

func setup(parent:Node3D,land:ValleySurface,waiting:Vector3,shore_point:Vector3,actors:Array[NathanBodyVisual],patient:Node3D,wrap:MeshInstance3D,parked:Vector3)->void:
	surface=land;meeting=waiting;shore=shore_point;people=actors;lee=patient;cover=wrap
	# Lazy load the visual only when the beacon is actually activated (or a
	# save from that point restored). No second playable vehicle/body/solver.
	vehicle=load("res://world/rescue_transport25.gd").new();vehicle.name="ServiceConvoy";parent.add_child(vehicle)
	var a:Array[Vector3]=[];var b:Array[Vector3]=[]
	for s in range(168,-1,-8):a.append(lane_point(float(s),-2.6))
	var edge:=ground(meeting+Vector3(-3.9,0,1.8))
	a.append(ground(meeting+Vector3(1.,0,-4.)));a.append(edge)
	# A rounded turn through the shore clearing, then back down the same
	# established corridor, not an instant 180-degree vehicle rotation.
	b.append(edge);b.append(ground(edge+Vector3(-2.8,0,2.4)));b.append(ground(edge+Vector3(-6.3,0,2.0)));b.append(ground(edge+Vector3(-7.3,0,-2.5)));b.append(ground(meeting+Vector3(-4.4,0,-10.0)))
	for s in range(0,249,8):b.append(lane_point(float(s),2.6))
	make_curve(incoming,a);make_curve(outgoing,b)
	# If the player parked in the selected lane, create a gentle lateral
	# diversion on the same road. No physics impulse to the parked vehicle.
	clear_parked(incoming,parked);clear_parked(outgoing,parked)
	exit_point=outgoing.sample_baked(outgoing.get_baked_length())
	shell=AnimatableBody3D.new();shell.name="ConvoyHull";shell.sync_to_physics=false;shell.collision_layer=8;shell.collision_mask=0;vehicle.add_child(shell)
	for dimensions in [[Vector3(.98,.85,2.38),Vector3(0,.60,-.04)],[Vector3(.79,.48,2.07),Vector3(0,.35,3.47)]]:
		var box:=BoxShape3D.new();box.size=dimensions[0];var cs:=CollisionShape3D.new();cs.shape=box;cs.position=dimensions[1];shell.add_child(cs)
	bay=road_transform(incoming,incoming.get_baked_length());vehicle.global_transform=bay
	for i in 2:
		var seat:Transform3D=vehicle.seat_world(i)
		var person:=people[i];var hip:=.94
		if person.skeleton!=null and person.bones.has("pelvis"):hip=person.to_local(person.skeleton.to_global(person.rest_global.pelvis.origin)).y
		pelvis_heights.append(hip)
		feet.append(ground(seat.origin+bay.basis.x*(-1.16 if i==0 else 1.16)))
	posts.append(ground(meeting));posts.append(ground(shore+Vector3(.66,0,-.08)))

func ground(p:Vector3)->Vector3:return Vector3(p.x,surface.height_at(p.x,p.z)+.035,p.z)
func lane_point(back:float,lane:float)->Vector3:
	var s:=surface.length-back;var p:=surface.position_at(s)
	var tangent:=(surface.position_at(minf(s+1.,surface.length))-surface.position_at(s-1.)).slide(Vector3.UP).normalized()
	return ground(p+tangent.cross(Vector3.UP)*lane)
func make_curve(curve:Curve3D,points:Array[Vector3])->void:
	curve.bake_interval=.65
	for i in points.size():
		var prev:=points[maxi(i-1,0)];var p:=points[i];var next:=points[mini(i+1,points.size()-1)]
		var tangent:=(next-prev).normalized()
		curve.add_point(p,-tangent*p.distance_to(prev)*.23,tangent*p.distance_to(next)*.23)
func clear_parked(curve:Curve3D,parked:Vector3)->void:
	var s:=curve.get_closest_offset(parked);var near_tf:=road_transform(curve,s)
	var local:=near_tf.affine_inverse()*parked
	if absf(local.x)>=3. or absf(local.y)>3. or absf(local.z)>6.:return
	# The hull's tail is 4.5m behind its origin. Keep clearance through the turn.
	var shifted:=3.05-absf(local.x);var side:=-1. if local.x>=0. else 1.
	var adjusted:Array[Vector3]=[]
	for i in curve.point_count:
		var p:=curve.get_point_position(i);var along:=curve.get_closest_offset(p)
		var influence:=smoothstep(-15.,-5.,along-s)*(1.-smoothstep(6.,16.,along-s))
		if influence>.0 and i>0 and i<curve.point_count-1:
			var tf:=road_transform(curve,along);p=ground(p+tf.basis.x*shifted*side*influence)
		adjusted.append(p)
	curve.clear_points();make_curve(curve,adjusted)

func waiting_for_player(player:Vector3)->bool:
	if not is_instance_valid(vehicle) or not vehicle.visible or vehicle.global_position.distance_squared_to(player)>70.:return false
	var q:=vehicle.to_local(player)
	return absf(q.x)<1.18 and absf(q.y)<2.15 and q.z> -4.55 and q.z<4.85
func hide_convoy()->void:
	if is_instance_valid(shell):shell.collision_layer=0
	vehicle.hide();vehicle.set_lights(false);vehicle.set_engine(false);vehicle.set_travel(0.,0.);finished=false;last_arrival=-2.;last_after=-1.;prev_dist=-1.

func road_transform(curve:Curve3D,s:float)->Transform3D:
	var d:=curve.get_baked_length();var p:=curve.sample_baked(s,true)
	var t:=curve.sample_baked(minf(d,s+.45),true)-curve.sample_baked(maxf(0.,s-.45),true)
	return Transform3D(Basis.looking_at(t.normalized(),Vector3.UP),p)
func ramp(t:float,a:float,b:float)->float:return smoothstep(a,b,t)
func yaw_for(d:Vector3)->float:return atan2(-d.x,-d.z)
func yaw_lerp(a:float,b:float,t:float)->float:return a+angle_difference(a,b)*t
static func prone_basis()->Basis:return Basis(Vector3.RIGHT,-PI*.5)*Basis(Vector3.UP,PI)
func rest_lee()->Transform3D:return Transform3D(prone_basis(),shore+Vector3(0,.25,.72))
func bed_lee()->Transform3D:
	# patient_world is the centre of the mattress; the actor's origin is at
	# the soles. With -PI/2 on X his head points to local vehicle -Z.
	var deck:Transform3D=vehicle.patient_world()
	return deck*Transform3D(prone_basis(),Vector3(0,.16,.83))
func wrap_at_patient()->void:
	# Reuse the original blanket and keep its centre registered to the patient
	# throughout lift, carrying and deck travel, including restored saves.
	var feet_position:=lee.global_transform
	var up:Vector3=-feet_position.basis.z.normalized()
	var yaw:=yaw_for(feet_position.basis.y)
	cover.global_transform=Transform3D(Basis(Vector3.UP,yaw),feet_position.origin+feet_position.basis.y*.72+up*.06)
func set_pose(i:int,t:Transform3D,seat:float,gait:float,lift:float,phase:float)->void:
	var person:=people[i];person.global_transform=t
	for key in person.animated_carriers:
		person.skeleton.set_bone_pose_position(person.bones[key],person.base_pos[key])
		person.skeleton.set_bone_pose_rotation(person.bones[key],person.base_rot[key])
	# Bend from the hips and lower the pelvis, rather than leaving a standing
	# pair with arms locked horizontally in the old handoff pose.
	if person.bones.has("pelvis"):
		var hip:Vector3=person.base_pos.pelvis;hip.y-=.43*lift;person.skeleton.set_bone_pose_position(person.bones.pelvis,hip)
	person.rot("spine",-.12*seat-.37*lift)
	for side in ["L","R"]:
		var swing:=sin(phase+(0. if side=="L" else PI))*gait
		person.rot("thigh_"+side,-1.05*seat-.62*lift+swing*.43)
		person.rot("shin_"+side,1.35*seat+.82*lift+maxf(-swing,0.)*.63)
		person.rot("foot_"+side,-.30*seat-.23*lift-swing*.13)
		person.rot("upper_"+side,-.09-.64*seat-.68*lift-swing*.23)
		person.rot("lower_"+side,-.18-.69*seat-.47*lift-maxf(swing,0.)*.21)
		var side_sign:=-1. if side=="L" else 1.
		if seat>.001:
			var grip:=Vector3(side_sign*.32,1.07,-.255) if i==0 else Vector3(side_sign*.30,1.22,.35)
			reach(person,side,vehicle.to_global(grip),seat)
			var rail:=vehicle.to_global(Vector3(side_sign*.36,.42,.12 if i==0 else .78))
			var ankle:=person.skeleton.to_global(person.skeleton.get_bone_global_pose(person.bones["foot_"+side]).origin)
			person.align_rider_leg(side,ankle.lerp(rail,seat),t.basis)
		elif lift>.001:
			var ankle:=person.to_global(Vector3(side_sign*.15,.105,.04))
			person.align_rider_leg(side,ankle,t.basis)
func reach(p:NathanBodyVisual,side:String,target:Vector3,weight:float)->void:
	var rest:=p.skeleton.to_global(p.skeleton.get_bone_global_pose(p.bones["hand_"+side]).origin)
	p.align_driver_arm(side,rest.lerp(target,weight))
func seat_pose(i:int)->Transform3D:
	var seat:Transform3D=vehicle.seat_world(i)
	# The old 16-bone responder rig faces -Z like the NR700. Offset its
	# rest pelvis, not its head/boot, to the authored seating marker.
	return seat*Transform3D(Basis.IDENTITY,Vector3(0,-pelvis_heights[i],0))
func place_walk(i:int,start:Vector3,end:Vector3,t:float,facing:float,time:float,bend:=0.0)->void:
	var u:=clampf(t,0.,1.);var walk:=sin(PI*u);var pos:=start.lerp(end,u)
	var phase:=time*7.7+float(i)*.97
	pos.y+=walk*.025*absf(sin(phase))
	var delta:=end-start;var yaw:=yaw_lerp(yaw_for(delta),facing,smoothstep(.72,1.,u)) if delta.length_squared()>.001 else facing
	set_pose(i,Transform3D(Basis(Vector3.UP,yaw),pos),0.,walk,bend,phase)

func apply(arrival:float,after:float,dt:float)->void:
	if not is_instance_valid(vehicle):return
	# after < 0: handoff has not yet been accepted. All poses are functions
	# of these two bounded clocks, so loading a save needs no reparent/seek.
	var departing:=after>=LEAVE
	var hidden_far:=after>=GONE
	if hidden_far and finished:return
	# A crew that has reached the bank can wait indefinitely. Skip all prop
	# transforms and bone writes until input arrives; refresh(dt=0) still reapplies them.
	if dt>0. and arrival==ARRIVED and after<0. and last_arrival==arrival and last_after==after:return
	finished=hidden_far;last_arrival=arrival
	var driving:=arrival<DRIVE or departing
	var curve:=outgoing if departing else incoming
	var length:=curve.get_baked_length()
	var distance:=length
	if arrival<DRIVE:
		var u:=clampf(arrival/DRIVE,0.,1.)
		# Constant travel, then progressively slower over the last 25%.
		distance=length*(u/.875 if u<=.75 else (.75+(u-.75)-2.*(u-.75)*(u-.75))/.875)
	elif departing:
		var u:=clampf((after-LEAVE)/(GONE-LEAVE),0.,1.)
		distance=length*((u*u/.36) if u<.18 else u-.09)/.91
	var road:=road_transform(curve,distance) if driving else bay
	if departing and distance<4.:
		road.basis=bay.basis.slerp(road.basis,smoothstep(0.,4.,distance))
	vehicle.global_transform=road
	# Lights stay on during the entire transfer. End beyond 200 m, well
	# outside the near scene; do not hide the moment REPACK/COMPLETE begins.
	vehicle.visible=not hidden_far
	shell.collision_layer=0 if hidden_far else 8
	if vehicle.lights==hidden_far:vehicle.set_lights(not hidden_far)
	var run_idle:=not hidden_far and (arrival<DRIVE or after>=REMOUNT)
	if vehicle.idle_requested!=run_idle:vehicle.set_engine(run_idle)
	var speed:=0. if dt<=0. or prev_dist<0. or not driving or (departing and last_after<LEAVE) else clampf(absf(distance-prev_dist)/dt,0.,16.)
	vehicle.set_travel(speed,dt);prev_dist=distance;last_after=after
	for p in people:p.visible=not hidden_far
	lee.visible=not hidden_far;cover.visible=not hidden_far
	if hidden_far:return
	var idle_yaw:=yaw_for(shore-meeting)
	var home:=rest_lee();var deck:=bed_lee()
	if after<0.:
		lee.global_transform=home
		for i in 2:
			var seated:=seat_pose(i);var face:=idle_yaw if i==0 else yaw_for(shore-posts[i]);var p:=Transform3D(Basis(Vector3.UP,face),feet[i]);var offset:=float(i)*.28
			if arrival<=DRIVE+offset:set_pose(i,seated,1.,0.,0.,0.)
			elif arrival<FOOT+offset:
				var u:=ramp(arrival,DRIVE+offset,FOOT+offset);var tf:=seated.interpolate_with(p,u);tf.origin.y+=sin(PI*u)*.11;set_pose(i,tf,1.-u,sin(u*PI)*.35,0.,u*PI)
			else:place_walk(i,feet[i],posts[i],ramp(arrival,FOOT+offset,ARRIVED),face,arrival,(.64 if i==1 else 0.)*ramp(arrival,ARRIVED-.7,ARRIVED))
	else:
		var load_t:=ramp(after,CARRY,LOWER)
		var body_t:=home.interpolate_with(deck,load_t)
		# Follow the terrain to the deck and lower only once the team has
		# physically reached it. There is no second copy of the man.
		body_t.origin.y+=.57*ramp(after,LIFT,CARRY)*(1.-ramp(after,LOWER,LOADED))
		lee.global_transform=body_t
		var patient_mid:=body_t.origin+body_t.basis.y*.78
		for i in 2:
			var sign_side:=-1. if i==0 else 1.;var flank:=patient_mid+body_t.basis.x*sign_side*.46
			var carry_foot:=Vector3(flank.x,lerpf(shore.y,bay.origin.y,load_t),flank.z)
			var face:=yaw_for(patient_mid-carry_foot)
			if after<LIFT:place_walk(i,posts[i],carry_foot,ramp(after,0.,LIFT),face,after,(.64 if i==1 else 0.)*(1.-ramp(after,0.,1.))+ramp(after,LIFT-1.,LIFT)*.72)
			elif after<LOADED:
				var bend:=.72-.40*ramp(after,LIFT,CARRY)+.32*ramp(after,LOWER,LOADED)
				set_pose(i,Transform3D(Basis(Vector3.UP,face),carry_foot),0.,sin(PI*load_t)*.64,bend,after*7.0+i)
			elif after<REMOUNT:place_walk(i,carry_foot,feet[i],ramp(after,LOADED,REMOUNT),yaw_for(-bay.basis.z),after,.64*(1.-ramp(after,LOADED,LOADED+.9)))
			elif after<LEAVE:
				var u:=ramp(after,REMOUNT,LEAVE);var tf:=Transform3D(Basis(Vector3.UP,yaw_for(-bay.basis.z)),feet[i]).interpolate_with(seat_pose(i),u);tf.origin.y+=sin(PI*u)*.11
				set_pose(i,tf,u,sin(u*PI)*.35,0.,u*PI)
			else:set_pose(i,seat_pose(i),1.,0.,0.,0.)
			# Hands meet the near edge of the blanket, not thin air behind
			# the rescuer's back. Retain the original rigs and bone lengths.
			if after>LIFT-1.0 and after<LOADED+.65:
				var grasp:=ramp(after,LIFT-1.,LIFT)*(1.-ramp(after,LOADED,LOADED+.65))
				for side in ["L","R"]:
					var palm:=patient_mid+body_t.basis.x*sign_side*.27+Vector3.UP*.11+people[i].global_basis.x*(-.195 if side=="L" else .195)
					reach(people[i],side,palm,grasp)
	wrap_at_patient()
