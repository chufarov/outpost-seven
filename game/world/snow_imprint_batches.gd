extends RefCounted
class_name SnowImprintBatches
# Compact per-surface spatial batches. Every accepted row has a visible slot;
# bounded arrays, no per-imprint nodes, only touched tiles rebuilt on expiry.
const ATLAS:="res://assets/stage19_snow_imprints.glb"
const SHADER:="res://graphics/snow_imprint_stage19.gdshader"
var owner:Node3D
var tiles:Dictionary={}
var meshes:Array[Mesh]=[]
var material:ShaderMaterial
var capacity:int
var tile_size:float
var boot:bool
var fade_start:float
var fade_end:float
func setup(n:Node3D,is_boot:bool,cap:int,size:float,start:float,end:float)->void:
	owner=n;boot=is_boot;capacity=cap;tile_size=size;fade_start=start;fade_end=end
	var source:=load(ATLAS) as PackedScene
	if source==null:return
	var scene:=source.instantiate()
	for name in (["BootImprint"] if boot else ["SkiImprint","BeltImprint"]):
		var m:=scene.find_child(name,true,false) as MeshInstance3D
		if m!=null:meshes.append(m.mesh)
	scene.free()
	material=ShaderMaterial.new();material.shader=load(SHADER)
	material.set_shader_parameter("fade_start",start);material.set_shader_parameter("fade_end",end);material.set_shader_parameter("boot_print",boot)
func mesh_for(kind:int)->int:
	return 0 if boot or kind<2 else 1
func key_for(r:Array)->Vector3i:
	return Vector3i(floori(float(r[0])/tile_size),mesh_for(int(r[9])),floori(float(r[2])/tile_size))
func position_for(r:Array)->Transform3D:
	var p:=Vector3(r[0],r[1],r[2]);var n:=Vector3(r[3],r[4],r[5]).normalized();var f:=Vector3(r[6],r[7],r[8]).slide(n).normalized()
	return Transform3D(Basis(n.cross(f).normalized(),n,f),p+n*(.011 if boot else .018))
func set_slot(mm:MultiMesh,i:int,r:Array)->void:
	mm.set_instance_transform(i,position_for(r));mm.set_instance_color(i,Color.WHITE)
	mm.set_instance_custom_data(i,Color(fposmod(float(r[10]),4096.)/4096.,float(boot and int(r[9])==1),0.,1.))
func append(r:Array)->Array:
	var key:=key_for(r)
	if not tiles.has(key):
		var k:=key.y
		if k>=meshes.size():return r
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.use_colors=true;mm.mesh=meshes[k];mm.instance_count=capacity;mm.visible_instance_count=0
		var node:=MultiMeshInstance3D.new();node.name="SnowImprintTile";node.multimesh=mm;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;owner.add_child(node)
		tiles[key]={"node":node,"records":[]}
	var t:Dictionary=tiles[key];var a:Array=t.records
	var displaced:Array=[]
	if a.size()>=capacity:
		displaced=a.pop_front()
		a.append(r);redraw(key)
	else:
		var mm:MultiMesh=t.node.multimesh
		set_slot(mm,a.size(),r);a.append(r);mm.visible_instance_count=a.size()
	return displaced
func redraw(key:Vector3i)->void:
	var t:Dictionary=tiles[key];var a:Array=t.records
	if a.is_empty():
		t.node.queue_free();tiles.erase(key);return
	var mm:MultiMesh=t.node.multimesh
	for i in range(a.size()):set_slot(mm,i,a[i])
	mm.visible_instance_count=a.size()
func remove_rows(drop:Array)->void:
	var affected:Dictionary={}
	for r in drop:
		var key:=key_for(r)
		if not tiles.has(key):continue
		var a:Array=tiles[key].records
		a.erase(r);affected[key]=true
	for k in affected.keys():redraw(k)
func clear()->void:
	for t in tiles.values():t.node.queue_free()
	tiles.clear()
func set_clock(clock:float)->void:
	if material!=null:material.set_shader_parameter("snow_clock",fposmod(clock,4096.))
func valid_row(r:Array)->bool:
	if r.size()!=11:return false
	for i in range(11):
		var val=r[i]
		if not (val is float or val is int) or not is_finite(float(val)) or absf(float(val))>(604800 if i==10 else 1600):return false
	if int(r[9]) not in ([0,1] if boot else [0,1,2]) or float(r[9])!=float(int(r[9])) or float(r[10])<0.:return false
	var n:=Vector3(r[3],r[4],r[5]);var f:=Vector3(r[6],r[7],r[8])
	return n.length_squared()>.5 and n.length_squared()<1.5 and n.y>.2 and f.length_squared()>.5 and f.length_squared()<1.5 and f.slide(n.normalized()).length_squared()>.25
