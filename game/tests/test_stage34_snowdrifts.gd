extends SceneTree
# Real main scene and real SnowFooting collider, both source and exported PCK.
var checks:=0
var failed:=0
var max_error:=0.
var min_normal_y:=1.
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1;push_error("STAGE34_FAIL "+label)
func check_hit(cabin:CabinWorld,x:float,z:float,ground_only:=true)->void:
	var y:=cabin.surface.height_at(x,z)
	var query:=PhysicsRayQueryParameters3D.create(Vector3(x,y+.9,z),Vector3(x,y-1.,z),1)
	var hit:=cabin.get_world_3d().direct_space_state.intersect_ray(query)
	var err:=absf(hit.position.y-y) if not hit.is_empty() else INF
	var enough:=not hit.is_empty() and err<.081
	if enough and ground_only:
		enough=hit.collider.is_in_group("snow_footing")
	if enough:
		max_error=maxf(max_error,err)
		min_normal_y=minf(min_normal_y,hit.normal.y)
	ck(enough,"physical terrain, analytic position and stable normal "+str([x,z,err]))
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g)
	await physics_frame;await physics_frame
	var cabin:CabinWorld=g.cabin
	var surf:ValleySurface=cabin.surface
	var terrain:=cabin.find_mesh(cabin.get_node("terrain_near_stage18"))
	ck(terrain.mesh.get_surface_count()==1,"one existing surface")
	ck(terrain.mesh.get_faces().size()==9480,"3,160 triangles, no added geometry budget")
	ck(terrain.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no added shadow pass")
	ck(terrain.material_override in cabin.land_snow_materials,"common unmodified ground materials")
	var drift_max:=0.;var displaced:=0
	for x in range(-33,43,3):
		for z in range(-18,34,3):
			var lift:=surf.snowdrift_height(x,z)
			drift_max=maxf(drift_max,lift)
			if lift<=.0009:continue
			displaced+=1
			ck(surf.nearest(Vector3(x,0,z)).distance>10.5,"mesh vertex beyond protected road")
			check_hit(cabin,x,z)
			check_hit(cabin,x+.66,z+1.19)
	ck(displaced==102,"authored vertices, no broad ground change")
	ck(drift_max>.40 and drift_max<=.55,"winter drift depth .42 m")
	var max_road_lift:=0.
	for distance in range(0,66,2):
		var a:=surf.position_at(float(distance));var b:=surf.position_at(float(distance)+.8)
		var tangent:Vector3=(b-a).slide(Vector3.UP).normalized()
		var side:=tangent.cross(Vector3.UP)
		for lateral in [-6.,-4.,-2.,0.,2.,4.,6.]:
			var point:Vector3=a+side*lateral
			var lift:=surf.snowdrift_height(point.x,point.z)
			max_road_lift=maxf(max_road_lift,lift)
			ck(lift==0.,"road/shoulder exactly unchanged")
	var protected:Array[Vector2]=[Vector2.ZERO,Vector2(5.7,.55),Vector2(6.9,.55),Vector2(8.35,6.1),
		Vector2(10,7),Vector2(9,11),Vector2(10,11),Vector2(11.5,16.),Vector2(6,-6),
		Vector2(-57,0),Vector2(60,0),Vector2(0,60),Vector2(0,-60),
		Vector2(g.rescue.opening.x,g.rescue.opening.z),Vector2(g.rescue.shore.x,g.rescue.shore.z)]
	for point in protected:ck(surf.snowdrift_height(point.x,point.y)==0.,"unchanged fixture, seam, or rescue site "+str(point))
	ck(min_normal_y>.90,"walkable slopes, physical normal")
	await check_legacy_save(g)
	print("STAGE34_RELIEF %d/%d max_y_error=%.6f drift_max=%.3f min_normal_y=%.6f max_road_lift=%.3f"%[checks-failed,checks,max_error,drift_max,min_normal_y,max_road_lift])
	await g.shutdown(failed)

func check_legacy_save(g:Node)->void:
	# Exercise the normal save/load entry points with a synthetic legacy save
	# on two real snow ridges. All I/O stays inside this fixture's isolated user://.
	var surface:ValleySurface=g.cabin.surface
	var foot:=Vector2(-12.,12.)
	var sled:=Vector2(-6.,18.)
	var foot_y:=surface.height_at(foot.x,foot.y,false)
	var sled_y:=surface.height_at(sled.x,sled.y,false)
	var foot_lift:=surface.snowdrift_height(foot.x,foot.y)
	var sled_lift:=surface.snowdrift_height(sled.x,sled.y)
	ck(minf(foot_lift,sled_lift)>.10,"legacy fixture covers significant drift height")
	g.save_path="user://stage34_legacy_terrain_qa.json"
	g.state.bed=4;g.player.active=true
	g.save_game()
	var old:=OutpostSave.load_data(g.save_path)
	old.erase("terrain_revision")
	old.player=[foot.x,foot_y+.02,foot.y]
	old.departure.vehicle.position=[sled.x,sled_y+.62,sled.y]
	old.departure.tracks={"version":2,"clock":2.0,"records":[[sled.x,sled_y,sled.y,0.,1.,0.,0.,0.,1.,0,1.]]}
	old.footprints={"version":2,"clock":2.0,"records":[[foot.x,foot_y,foot.y,0.,1.,0.,0.,0.,1.,0,1.]]}
	ck(OutpostSave.save(old,g.save_path),"legacy fixture written")
	var old_json:=FileAccess.get_file_as_string(g.save_path)
	g.restore_game()
	ck(FileAccess.get_file_as_string(g.save_path)==old_json,"old source remains byte-equivalent on load")
	ck(absf(g.player.position.y-(foot_y+.02+foot_lift))<.001,"old player lifted once at same XZ")
	ck(absf(g.cabin.sled.position.y-(sled_y+.62+sled_lift))<.001,"old parked sled lifted once")
	ck(g.cabin.footprints.records.size()==1 and absf(g.cabin.footprints.records[0][1]-foot_y-foot_lift)<.001,"old boot print follows terrain")
	ck(g.cabin.tracks.samples.size()==1 and absf(g.cabin.tracks.samples[0][1]-sled_y-sled_lift)<.001,"old sled track follows terrain")
	g.save_game()
	var updated:=OutpostSave.load_data(g.save_path)
	ck(updated.get("terrain_revision")==OutpostSave.TERRAIN_REVISION,"new save records its terrain revision")
	g.restore_game()
	ck(absf(g.player.position.y-float(updated.player[1]))<.001 and absf(g.cabin.sled.position.y-float(updated.departure.vehicle.position[1]))<.001,"new save not lifted again")
	for i in 30:await physics_frame
	ck(g.player.is_on_floor() and g.player.position.is_finite(),"normal legacy load settles on the real drift")
	g.player.rotation.y=PI
	var start:Vector3=g.player.position
	Input.action_press("forward")
	var grounded:=0
	for i in 120:
		await physics_frame
		if g.player.is_on_floor() and g.player.position.is_finite():grounded+=1
	Input.action_release("forward")
	ck(grounded==120 and g.player.position.distance_to(start)>2.5,"actual player crosses drift grounded")
	ck(g.cabin.footprints.records.size()>1,"fresh footsteps on actual sculpted snow")
