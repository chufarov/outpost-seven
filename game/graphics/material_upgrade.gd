extends RefCounted
class_name WinterMaterialUpgrade
var materials:Dictionary={}
func upgraded(source:Material)->Material:
	if not source is StandardMaterial3D:return source
	var name:=String(source.resource_name).to_lower()
	var key:="pine" if name.contains("pine panels") else "floor" if name.contains("oiled floor") else "darkwood" if name.contains("charcoal vertical") else ""
	var ice:=name.contains("frozen lake")
	var snow:=name.contains("snow") and not name.contains("track")
	if key=="" and not ice and not snow:return source
	var id:=source.get_instance_id()
	if materials.has(id):return materials[id]
	var m:=source.duplicate() as StandardMaterial3D
	if key!="" or ice:
		var tag:="ice" if ice else key
		var folder:="res://graphics/textures/stage04_"+tag
		m.normal_enabled=true;m.normal_texture=load(folder+"_normal.png");m.normal_scale=.55 if ice else .38
		m.roughness_texture=load(folder+"_rough.png");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.roughness=1.
		if ice:
			m.albedo_texture=load(folder+"_albedo.png");m.albedo_color=Color(.86,.87,.86);m.metallic=0.;m.metallic_specular=.48;m.uv1_scale=Vector3(10,10,10)
	if snow:
		m.albedo_color=Color(.94,.94,.91) if m.albedo_texture!=null else Color(.72,.74,.73);m.roughness=.91;m.metallic=0.;m.metallic_specular=.24
		if m.normal_enabled:m.normal_scale=.25
	materials[id]=m
	return m
func visit(n:Node)->void:
	if n is MeshInstance3D and n.mesh!=null:
		for i in range(n.mesh.get_surface_count()):
			var mat:Material=n.get_active_material(i)
			var m:=upgraded(mat)
			if m!=mat:n.set_surface_override_material(i,m)
	for c in n.get_children():visit(c)
