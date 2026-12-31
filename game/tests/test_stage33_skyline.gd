extends SceneTree
# Production visual mesh, no collisions. Independently check for visual
# occlusion of actual player/vehicle/rescue traversal samples.
var checks:=0
var failed:=0
func check(condition:bool,what:String)->void:
	checks+=1
	if not condition:
		failed+=1;push_error("STAGE33_FAIL "+what)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var group:Node3D=g.cabin.get_node("alpine_backdrop")
	var m:MeshInstance3D=g.cabin.find_mesh(group)
	check(m!=null,"mountain mesh present")
	if m==null:await g.shutdown(1);return
	check(group.find_children("*","CollisionObject3D",true,false).is_empty(),"mountain collision absent")
	check(m.mesh.get_surface_count()==1,"single surface")
	var vertices:PackedVector3Array=m.mesh.get_faces()
	check(vertices.size()==16320*3,"triangle budget unchanged")
	var rng:=INF
	var box:=m.global_transform*m.get_aabb()
	check(box.size.x>1200.0 and box.size.z>1250.0 and box.size.y>175.0 and box.size.y<400.0,"landscape scale bound")
	for i in vertices.size():
		vertices[i]=m.to_global(vertices[i])
		rng=minf(rng,vertices[i].y)
	check(rng>=-52. and rng<=-40.,"bank toe anchored beneath world")
	var probes:Array[Vector3]=[Vector3(13,0,16),Vector3(-12,0,-10),Vector3(0,0,0)]
	for i in 33:probes.append(g.cabin.surface.position_at(float(i)*25.))
	var q:Vector3=g.rescue.opening
	for off in [Vector3.ZERO,Vector3(0,0,20),Vector3(0,0,-20),Vector3(20,0,0),Vector3(-20,0,0)]:
		probes.append(q+off)
	var finite:=true
	for p in probes:
		var ground:float=g.cabin.surface.height_at(p.x,p.z)
		finite=finite and is_finite(ground)
		var from:=Vector3(p.x,box.end.y+1.,p.z)
		var nearest:=-INF
		for i in range(0,vertices.size(),3):
			var hit=Geometry3D.ray_intersects_triangle(from,Vector3.DOWN,vertices[i],vertices[i+1],vertices[i+2])
			if hit is Vector3:nearest=maxf(nearest,hit.y)
		check(nearest<ground-.40,"skyline does not occlude route/cabin/rescue "+str(p))
	check(finite,"surface service intact at every sampled point")
	print("STAGE33_SKYLINE ",checks-failed,"/",checks," bounds ",box)
	await g.shutdown(0 if failed==0 else 1)
