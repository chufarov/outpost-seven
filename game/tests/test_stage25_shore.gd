extends SceneTree
# Boot the real rescue location; applies equally to project and exported PCK.
var checks := 0
var passed := 0
func ck(value: bool, label: String) -> void:
	checks += 1
	if value: passed += 1
	else: push_error("SHORE: " + label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var broad: MeshInstance3D = game.cabin.find_mesh(game.cabin.get_node("lake_ice_preview"))
	var mat := broad.get_active_material(0) as ShaderMaterial
	ck(mat != null and mat.shader.resource_path.ends_with("lake_surface_25.gdshader"), "real lake uses the new material")
	if not mat: await game.shutdown(1);return
	var atlas := mat.get_shader_parameter("lake_masks") as Texture2D
	ck(atlas != null and atlas.get_size().is_equal_approx(Vector2(512,512)), "the local packed atlas loads")
	var bounds := broad.mesh.get_aabb()
	var corner := broad.to_global(bounds.position)
	var opposite := broad.to_global(bounds.end)
	var low := Vector2(minf(corner.x,opposite.x),minf(corner.z,opposite.z))
	var size := Vector2(absf(opposite.x-corner.x),absf(opposite.z-corner.z))
	ck(Vector2(mat.get_shader_parameter("lake_min")).distance_to(low) < .001, "maps start at the actual bank")
	ck(Vector2(mat.get_shader_parameter("lake_size")).distance_to(size) < .001, "maps span original quad")
	var water: MeshInstance3D = game.rescue.water_mesh
	var center := Vector2(water.global_position.x,water.global_position.z)
	ck(Vector2(mat.get_shader_parameter("break_center")).distance_to(center)<.001, "fissures centred on aperture")
	ck(mat.get_shader_parameter("powder_color") == preload("res://assets/valley_ground_snow_albedo.png"), "bank reuses terrain powder")
	ck(mat.get_shader_parameter("grain_normal") == preload("res://assets/valley_ground_snow_normal.png"), "bank reuses snow microstructure")
	ck(broad.mesh.get_surface_count()==1 and water.mesh.get_surface_count()==1, "single opaque sheet and water fan")
	var arrays := water.mesh.surface_get_arrays(0)
	var depths: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var good := depths.size()==vertices.size()
	var rim := 0
	var deep := 0
	for i in mini(depths.size(),vertices.size()):
		if vertices[i].length() < .001: good = good and depths[i].r < .01; deep+=1
		else: good = good and depths[i].r > .99; rim+=1
	ck(good and deep>0 and rim>1, "edge colour begins at real shallow boundary only")
	print("STAGE25_SHORE ",passed,"/",checks)
	await game.shutdown(0 if checks==passed else 1)
