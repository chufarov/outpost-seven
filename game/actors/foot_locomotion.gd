extends RefCounted
class_name FootLocomotion
## World-space planted feet. Physical controller is the only root-motion source.
## Contact points are cached until the next step; at most 3 raycasts per new step.
const ANKLE_OFFSET:=.082
const HALF_STANCE:=.115
class Foot:
	var ground:=Vector3.ZERO
	var normal:=Vector3.UP
	var yaw:=0.
	var start:=Vector3.ZERO
	var start_normal:=Vector3.UP
	var start_yaw:=0.
	var target:=Vector3.ZERO
	var target_normal:=Vector3.UP
	var target_yaw:=0.
	var ankle:=Vector3.ZERO
	var basis:=Basis.IDENTITY
	var swing:=false
	var elapsed:=0.
	var duration:=.30
	var lift:=.10
	var plant_id:=0
	var target_surface: StringName = &""
	var retargeted:=false
var feet:Array[Foot]=[Foot.new(),Foot.new()]
var initialized:=false
var previous:=Vector3.ZERO
var swing_index:=-1
var next_side:=0
var travelled:=0.
var speed:=0.
var velocity:=Vector3.ZERO
var surface_depth:=0.
var pelvis_drop:=0.
var events:Array[Dictionary]=[]
var query:=PhysicsRayQueryParameters3D.new()
var query_count:=0
var max_target_error:=0.
var last_floor:=false

func reset()->void:
	initialized=false;swing_index=-1;travelled=0.;speed=0.;velocity=Vector3.ZERO;pelvis_drop=0.;events.clear()
	for f in feet:f.swing=false;f.elapsed=0.

func nominal(body:Node3D,i:int)->Vector3:
	var side:float=-1. if i==0 else 1.
	return body.global_position+body.global_basis.x*side*HALF_STANCE

func ray_at(player:OutpostPlayer,p:Vector3)->Dictionary:
	query.from=p+Vector3.UP*.52;query.to=p-Vector3.UP*.85;query.collision_mask=1;query.exclude=[player.get_rid()]
	query_count+=1
	return player.get_world_3d().direct_space_state.intersect_ray(query)

func ground_at(player:OutpostPlayer,p:Vector3,yaw:float)->Dictionary:
	var hit:=ray_at(player,p)
	if hit.is_empty():return {"ok":false}
	var normal:Vector3=hit.normal;var center:Vector3=hit.position
	if normal.y<.45:return {"ok":false}
	var forward:=Basis(Vector3.UP,yaw)*Vector3.FORWARD
	var heel:=ray_at(player,center-forward*.105+Vector3.UP*.06)
	var toe:=ray_at(player,center+forward*.135+Vector3.UP*.06)
	# If the shoe straddles a tread edge, do not tilt a sole across two different levels.
	if not heel.is_empty() and not toe.is_empty() and absf(heel.position.y-toe.position.y)<.13:
		var candidate:Vector3=(normal+heel.normal+toe.normal).normalized()
		if candidate.y>.55:normal=candidate
	var ground := hit.collider as Node
	var material: StringName = &""
	if ground and ground.is_in_group(&"wood_footing"):material=&"wood"
	elif ground and ground.is_in_group(&"snow_footing"):material=&"snow"
	return {"ok":true,"point":center,"normal":normal.normalized(),"surface":material}

func foot_basis(yaw:float,n:Vector3)->Basis:
	var f:Vector3=(Basis(Vector3.UP,yaw)*Vector3.FORWARD).slide(n).normalized()
	if f.length_squared()<.5:f=Vector3.FORWARD
	return Basis.looking_at(f,n).orthonormalized()

func initialize(body:Node3D,player:OutpostPlayer)->void:
	var yaw:=body.global_rotation.y
	for i in range(2):
		var f:=feet[i];var hit:=ground_at(player,nominal(body,i),yaw)
		f.ground=hit.point if hit.get("ok",false) else nominal(body,i)
		f.normal=hit.normal if hit.get("ok",false) else Vector3.UP
		f.yaw=yaw;f.ankle=f.ground+f.normal*ANKLE_OFFSET;f.basis=foot_basis(yaw,f.normal);f.swing=false;f.plant_id+=1
	previous=player.global_position;initialized=true;next_side=0;swing_index=-1;travelled=0.;pelvis_drop=0.

func begin_step(body:Node3D,player:OutpostPlayer,i:int,dir:Vector3,stride:float,moving:bool)->bool:
	var f:=feet[i];var yaw:=body.global_rotation.y
	var target:=nominal(body,i)
	var duration:=clampf(stride/maxf(speed,.35)*(.85 if speed>2.3 else .96),.22,.52) if moving else .27
	if moving:
		# Predict actual travel during swing, then land ahead of body.
		target+=dir*(speed*duration+stride*.28)
	var hit:=ground_at(player,target,yaw)
	if not hit.get("ok",false):
		hit=ground_at(player,nominal(body,i),yaw)
		if not hit.get("ok",false):return false
	f.start=f.ground;f.start_normal=f.normal;f.start_yaw=f.yaw
	f.target_surface=hit.surface;f.target=hit.point;f.target_normal=hit.normal;f.target_yaw=yaw
	f.lift=.075+surface_depth*.11+clampf(speed/4.,0.,1.)*.045+maxf(0.,f.target.y-f.start.y)*.45
	f.duration=duration
	f.elapsed=0.;f.swing=true;f.retargeted=false;swing_index=i;travelled=0.
	return true

func update(body:Node3D,player:OutpostPlayer,dt:float)->void:
	if not initialized:initialize(body,player)
	var now:=player.global_position
	var delta:=now-previous;previous=now
	if delta.length()>.62:
		reset();initialize(body,player);return
	var planar:=Vector3(delta.x,0,delta.z)
	var raw:=planar/maxf(dt,.0001)
	velocity=velocity.lerp(raw,1.-exp(-18.*dt));speed=velocity.length()
	surface_depth=clampf((1.-player.surface_factor)/.24,0.,1.)
	travelled+=planar.length()
	var moving:=speed>.10
	var yaw:=body.global_rotation.y
	var dir:=velocity.normalized() if moving else -body.global_basis.z
	var stride:float=(lerpf(.30,.66,clampf(speed/1.5,0.,1.)) if speed<=1.5 else lerpf(.66,1.02,clampf((speed-1.5)/2.2,0.,1.)))*(1.-surface_depth*.24)
	if player.crouched:stride*=.68
	for active_i in range(2):
		var f:=feet[active_i]
		if not f.swing:continue
		var before_t:=clampf(f.elapsed/f.duration,0.,1.)
		if moving and before_t<.52 and before_t>.05 and not f.retargeted:
			var remain:=maxf(.065,f.duration-f.elapsed)
			var predicted:=nominal(body,active_i)+dir*(speed*remain+stride*.45)
			if (predicted-f.target).dot(dir)>.16:
				var hit:=ground_at(player,predicted,yaw)
				if hit.get("ok",false):
					var current:=f.ankle-f.normal*ANKLE_OFFSET
					f.start=current;f.start_normal=f.normal;f.start_yaw=f.yaw
					f.target_surface=hit.surface;f.target=hit.point;f.target_normal=hit.normal;f.target_yaw=yaw
					f.duration=remain;f.elapsed=0.;f.lift*=.5;f.retargeted=true
		f.elapsed=minf(f.elapsed+dt,f.duration)
		var t:=clampf(f.elapsed/f.duration,0.,1.)
		var e:=t*t*(3.-2.*t)
		var normal:=f.start_normal.lerp(f.target_normal,e).normalized()
		var pos:=f.start.lerp(f.target,e)
		var arc:=sin(PI*t)*f.lift
		f.ankle=pos+normal*ANKLE_OFFSET+Vector3.UP*arc
		f.basis=foot_basis(lerp_angle(f.start_yaw,f.target_yaw,e),normal)
		if t>=1.:
			f.ground=f.target;f.normal=f.target_normal;f.yaw=f.target_yaw
			f.ankle=f.ground+f.normal*ANKLE_OFFSET;f.basis=foot_basis(f.yaw,f.normal)
			f.swing=false;f.plant_id+=1
			events.append({"position":f.ground,"normal":f.normal,"forward":-f.basis.z,"side":active_i,"surface":f.target_surface})
			next_side=1-active_i
	# Recompute the active swing (running may have a short flight phase).
	swing_index=-1
	for active_i in range(2):
		if feet[active_i].swing:swing_index=active_i;break
	# Release support before a leg exceeds its physical reach. A fast run can
	# have both feet briefly airborne; a slow reversal uses an emergency short step.
	if swing_index>=0 and moving:
		var support:=1-swing_index
		if not feet[support].swing:
			var d:=nominal(body,support)-feet[support].ground
			var stair_gap:=maxf(d.y,0.)
			d.y=0.
			if (d.length()>.43 or stair_gap>.17) and speed>2.3:
				begin_step(body,player,support,dir,stride,true)
			elif d.length()>.40 or stair_gap>.12:
				var active:=feet[swing_index]
				var short:=.045 if stair_gap>.12 else .065
				if active.duration-active.elapsed>short:
					var dest:=nominal(body,swing_index)+dir*(speed*short+stride*.25)
					var hit:=ground_at(player,dest,yaw)
					if hit.get("ok",false):
						active.start=active.ankle-active.start_normal*ANKLE_OFFSET
						active.start_normal=active.normal;active.start_yaw=active.yaw
						active.target_surface=hit.surface;active.target=hit.point;active.target_normal=hit.normal;active.target_yaw=yaw
						active.duration=short;active.elapsed=0.;active.lift=.02;active.retargeted=true
	if swing_index<0:
		var i:=next_side
		var lag:float=(nominal(body,i)-feet[i].ground).dot(dir)
		var other_lag:float=(nominal(body,1-i)-feet[1-i].ground).dot(dir)
		if other_lag>lag+.16:i=1-i;lag=other_lag
		var reach_d0:=nominal(body,0)-feet[0].ground;reach_d0.y=0.
		var reach_d1:=nominal(body,1)-feet[1].ground;reach_d1.y=0.
		var guard:=maxf(reach_d0.length(),reach_d1.length())
		if guard>.40:i=0 if reach_d0.length()>reach_d1.length() else 1
		lag=(nominal(body,i)-feet[i].ground).dot(dir)
		var turn_error:=absf(angle_difference(feet[i].yaw,yaw))
		var settle_error:=nominal(body,i).distance_to(feet[i].ground)
		if not moving:
			var other:=1-i
			if absf(angle_difference(feet[other].yaw,yaw))>turn_error+.10 or nominal(body,other).distance_to(feet[other].ground)>settle_error+.13:i=other
			turn_error=absf(angle_difference(feet[i].yaw,yaw));settle_error=nominal(body,i).distance_to(feet[i].ground)
		if moving and (travelled>stride*.33 or lag>.20 or guard>.40):
			begin_step(body,player,i,dir,stride,true)
		elif not moving and (turn_error>.48 or settle_error>.30 or guard>.35):
			begin_step(body,player,i,dir,stride,false)
	for f in feet:
		if not f.swing:
			# One immutable contact position/orientation per entire stance.
			f.ankle=f.ground+f.normal*ANKLE_OFFSET;f.basis=foot_basis(f.yaw,f.normal)

func take_events()->Array[Dictionary]:
	var out:=events.duplicate()
	events.clear();return out
