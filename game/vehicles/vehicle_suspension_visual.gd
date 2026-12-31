extends Node3D
class_name VehicleSuspensionVisual
## Purely visual linkage. Real suspension compression is still calculated by
## the original four contact springs in OutpostSnowmobile._integrate_forces.
## Assets have local endpoints Y=-0.5/+0.5 (metres at unit scale).
var struts:Array[Node3D]=[]
var links:Array[Node3D]=[]
var lower_points:Array[Vector3]=[]
var upper_points:Array[Vector3]=[]
var last_y:Array[float]=[INF,INF]
var have_links:=false
const SHAFT_PATH:="res://assets/nr700_strut_stage20.glb"
const LINK_PATH:="res://assets/nr700_link_stage20.glb"
func _ready()->void:
	var shaft:=load(SHAFT_PATH) as PackedScene
	if shaft==null:return
	for i in range(2):
		var n:=shaft.instantiate() as Node3D;n.name="FrontDamper_%d"%i;add_child(n);struts.append(n)
	if ResourceLoader.exists(LINK_PATH):
		var arm:=load(LINK_PATH) as PackedScene
		if arm!=null:
			for i in range(4):
				var n:=arm.instantiate() as Node3D;n.name="FrontLink_%d"%i;add_child(n);links.append(n)
			have_links=true
static func between(lower:Vector3,upper:Vector3)->Transform3D:
	var delta:=upper-lower;var l:=delta.length()
	if l<.00001:return Transform3D(Basis.IDENTITY,lower)
	var y:=delta/l;var x:=y.cross(Vector3.FORWARD)
	if x.length_squared()<.0001:x=y.cross(Vector3.RIGHT)
	x=x.normalized();var z:=x.cross(y).normalized()
	return Transform3D(Basis(x,y*l,z),(lower+upper)*.5)
func update_from_skis(left:Node3D,right:Node3D,force:bool=false)->void:
	if struts.size()!=2:return
	if not force and absf(left.position.y-last_y[0])<.00025 and absf(right.position.y-last_y[1])<.00025:return
	last_y=[left.position.y,right.position.y]
	lower_points.clear();upper_points.clear()
	for i in range(2):
		var ski:=left if i==0 else right
		var sx:float=ski.position.x
		var lower:Vector3=ski.position+Vector3(0,.04,0)
		var upper:=Vector3(sx*.59,.79-.55,.38)
		lower_points.append(lower);upper_points.append(upper)
		struts[i].transform=between(lower,upper)
		if have_links:
			links[i*2].transform=between(lower,Vector3(sx*.48,.66-.55,.42))
			links[i*2+1].transform=between(ski.position,Vector3(sx*.48,.47-.55,.40))
