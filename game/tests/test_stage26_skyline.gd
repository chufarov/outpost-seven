extends SceneTree
# Inspect actual surface triangles (there must be NO mountain collision).
# User-facing route/shore must remain traversable; the scenery sits beyond it.
var total := 0
var passed := 0
func check(ok: bool, label_text: String) -> void:
	total += 1
	if ok: passed += 1
	else: push_error("SKYLINE: "+label_text)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var backdrop: Node3D = game.cabin.get_node("alpine_backdrop")
	var mountain: MeshInstance3D = game.cabin.find_mesh(backdrop)
	check(mountain != null, "production valley skyline is present")
	if not mountain: await game.shutdown(1);return
	check(backdrop.find_children("*","CollisionObject3D",true,false).is_empty(),"visual mesh does not alter physics")
	check(mountain.mesh.get_surface_count()==1,"single draw surface")
	var verts := mountain.mesh.get_faces()
	for i in range(verts.size()): verts[i] = mountain.to_global(verts[i])
	var q: Vector3 = game.rescue.opening
	var origin := q + Vector3(-3.2,1.8,-19.8)
	var hits := PackedFloat32Array()
	for heading in [-32.,-16.,0.,16.,32.]:
		var dir:=Vector3(sin(deg_to_rad(heading)),0.,cos(deg_to_rad(heading)))
		var nearest:=INF
		for i in range(0,verts.size(),3):
			var p = Geometry3D.ray_intersects_triangle(origin,dir,verts[i],verts[i+1],verts[i+2])
			if p is Vector3: nearest=minf(nearest,origin.distance_to(p))
		hits.append(nearest)
		check(is_finite(nearest) and nearest>105. and nearest<310.,"plausible far bank at heading "+str(heading))
	var hits_inside:=0
	var min_clearance:=INF
	for v in verts:
		if v.y < q.y: continue
		min_clearance=minf(min_clearance,Vector2(v.x-q.x,v.z-q.z).length())
		if Vector2(v.x-q.x,v.z-q.z).length() < 90.: hits_inside+=1
	check(hits_inside==0,"no mountain above the work surface within 90m")
	print("STAGE26_SKYLINE ",passed,"/",total,"; ray m ",hits,"; nearest above ice ",min_clearance," m; triangles ",verts.size()/3)
	await game.shutdown(0 if total==passed else 1)
