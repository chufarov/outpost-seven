extends RefCounted
class_name RideCameraRig
## A single active camera; collision is against the world, not player or sled.
const THIRD_PITCH:=-.38
const DISTANCE:=5.20
const FOCUS_HEIGHT:=.78
const RADIUS:=.20
var hull:=SphereShape3D.new()
var query:=PhysicsShapeQueryParameters3D.new()
var last_sled:RID
var last_clearance:=1.
func _init()->void:
	hull.radius=RADIUS;query.shape=hull;query.collision_mask=1;query.margin=.025

func chase_target(s:OutpostSnowmobile,yaw:float,pitch:float)->Transform3D:
	var forward:=s.global_basis.z.slide(Vector3.UP).normalized()
	if forward.length_squared()<.01:forward=Vector3.FORWARD
	var focus:=s.global_position+Vector3.UP*FOCUS_HEIGHT+forward*.18
	var rise:=clampf(-pitch,.10,1.05)
	var rear:=(-forward).rotated(Vector3.UP,yaw)
	var wish:=focus+rear*(DISTANCE*cos(rise))+Vector3.UP*(DISTANCE*sin(rise))
	var eye:=clear_position(s,focus,wish)
	var direction:=(focus-eye).normalized()
	if direction.length_squared()<.5:direction=forward
	return Transform3D(Basis.looking_at(direction,Vector3.UP),eye)

func clear_position(s:OutpostSnowmobile,focus:Vector3,wish:Vector3)->Vector3:
	var d:=wish-focus
	if d.length_squared()<.001:return wish
	if last_sled!=s.get_rid():last_sled=s.get_rid();query.exclude=[last_sled]
	query.transform=Transform3D(Basis.IDENTITY,focus);query.motion=d
	var space:=s.get_world_3d().direct_space_state
	var result:=space.cast_motion(query)
	last_clearance=1. if result.size()<2 else clampf(result[0],0.,1.)
	# Cast result is safe fraction, with room for the near plane.
	return focus+d*maxf(0.025,last_clearance-(.035/d.length() if last_clearance<.999 else 0.))

static func transition(from:Transform3D,to:Transform3D,t:float,arc:=0.)->Transform3D:
	var ease:=t*t*(3.-2.*t)
	var p:=from.origin.lerp(to.origin,ease)+Vector3.UP*sin(t*PI)*arc
	var q:=from.basis.orthonormalized().get_rotation_quaternion().slerp(to.basis.orthonormalized().get_rotation_quaternion(),ease)
	return Transform3D(Basis(q),p)

static func third_fov(walk_fov:float)->float:return clampf(walk_fov-10.,65.,96.)
