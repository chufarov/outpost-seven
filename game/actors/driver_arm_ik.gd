extends RefCounted
class_name DriverArmIK
## Two-bone arm solve in skeleton space. Bone lengths remain unchanged.
static func solve(s:Skeleton3D, upper:int, lower:int, palm:int, shoulder:Vector3, wrist:Vector3, pole:Vector3, palm_basis:Basis, upper_reference:=Basis.IDENTITY, lower_reference:=Basis.IDENTITY)->float:
	var a:=s.get_bone_rest(lower).origin.length()
	var b:=s.get_bone_rest(palm).origin.length()
	var delta:=wrist-shoulder
	var dist:=clampf(delta.length(),absf(a-b)+.001,a+b-.001)
	var axis:=delta.normalized()
	if axis.length_squared()<.5:axis=Vector3.FORWARD
	var bend:=(pole-shoulder).slide(axis).normalized()
	if bend.length_squared()<.5:bend=Vector3.DOWN.slide(axis).normalized()
	if bend.length_squared()<.5:bend=Vector3.RIGHT.slide(axis).normalized()
	var along:=(a*a+dist*dist-b*b)/(2.*dist)
	var elbow:=shoulder+axis*along+bend*sqrt(maxf(a*a-along*along,0.))
	var end:=shoulder+axis*dist
	var ub:=aim(upper_reference,elbow-shoulder)
	s.set_bone_global_pose(upper,Transform3D(ub,shoulder))
	var lb:=aim(lower_reference,end-elbow)
	s.set_bone_global_pose(lower,Transform3D(lb,elbow))
	s.set_bone_global_pose(palm,Transform3D(palm_basis,end))
	return end.distance_to(wrist)

static func aim(reference:Basis, direction:Vector3)->Basis:
	var y:=direction.normalized()
	var x:=reference.x.slide(y).normalized()
	if x.length_squared()<.5:x=reference.z.cross(y).normalized()
	if x.length_squared()<.5:x=Vector3.RIGHT.slide(y).normalized()
	return Basis(x,y,x.cross(y).normalized()).orthonormalized()
