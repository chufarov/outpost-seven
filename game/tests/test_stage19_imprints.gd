extends SceneTree
# Actual walk and drive from Main; observer only for photographs. Pool stress
# and old schema migration are separate checks, not faked gameplay.
var photo_dir:=""
var before:=false
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if ok:print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func ticks(n:int)->void:
	for i in range(n):await physics_frame
func photo(g:Node,name:String,pos:Vector3,target:Vector3)->void:
	if photo_dir=="" or DisplayServer.get_name()=="headless":return
	var observer:=Camera3D.new();observer.name="Imprint_QA_Observer";observer.fov=52.;observer.near=.04;observer.far=750.;g.add_child(observer);observer.global_position=pos;observer.look_at(target);observer.make_current()
	g.hint.text="";g.notice.text="";g.objective.text="";g.cross.hide();g.overlay.hide()
	await process_frame
	RenderingServer.force_draw(false,0.);await process_frame
	var img:=root.get_texture().get_image();var result:=img.save_png(photo_dir.path_join(name+".png"))
	print("IMPRINT_CAPTURE ",name," ",img.get_size()," result=",result)
	observer.queue_free()
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--imprint-photos="):photo_dir=arg.trim_prefix("--imprint-photos=")
		if arg=="--imprints-before":before=true
	if photo_dir!="":DirAccess.make_dir_recursive_absolute(photo_dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage19_imprint_qa.json";await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	var initial:Vector3=g.cabin.surface.position_at(45.)
	g.player.position=initial+Vector3.UP*.04;g.player.rotation.y=0.;g.player.reset_view()
	await ticks(60)
	Input.action_press("forward");await ticks(135);Input.action_release("forward");await ticks(40)
	var prints:Array=g.cabin.footprints.records;print("WALK_IMPRINT_COUNT ",prints.size())
	check(prints.size()>=4,"real outdoor walk leaves multiple prints")
	if not before:
		var sides:={}
		for r in prints:sides[int(r[9])]=true
		check(sides.has(0) and sides.has(1),"left and right contact identifiers")
	if not prints.is_empty():
		var r:Array=prints.back()
		var p:=Vector3(r[0],r[1],r[2]);var d:=Vector3(r[6],r[7],r[8]);await photo(g,"boot_prints",p-d*.75+Vector3.UP*1.35,p-d*.55)
	await g.qa_at("dash_snow","primary","clear_dash_snow");await g.qa_at("mount","place","gear_mount");await ticks(6)
	g.send_action("vehicle_engine")
	Input.action_press("forward");g.send_action("forward");await ticks(12);Input.action_release("forward");g.send_action("forward",false)
	var route:Dictionary=await g.qa_drive_to(65.,2400)
	print("DRIVE_IMPRINT_ROUTE ",JSON.stringify(route))
	check(bool(route.ok),"actual ride on original route")
	var s:OutpostSnowmobile=g.cabin.sled;var forward:=s.global_basis.z.normalized()
	var tracks:Array=g.cabin.tracks.samples
	print("RIDE_IMPRINT_COUNT ",tracks.size())
	check(tracks.size()>80,"actual loaded contacts leave ski/tread trail")
	if not before:
		var kinds:={};var max_surface:=0.
		for row in tracks:
			kinds[int(row[9])]=int(kinds.get(int(row[9]),0))+1
			var p:=Vector3(row[0],row[1],row[2])
			var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.1,p-Vector3.UP*.1,1,[s.get_rid()])
			var hit:Dictionary=g.cabin.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():max_surface=maxf(max_surface,absf(float(hit.position.y)-p.y))
		check(kinds.has(0) and kinds.has(1) and kinds.has(2),"separate left ski/right ski/central belt chains")
		print("IMPRINT_METRICS kinds=",kinds," max_ground_m=",max_surface)
		check(max_surface<.035,"recorded locations match physical ground")
	g.departure.qa_override=false;s.set_commands(0.,1.,0.);await ticks(60)
	var center:=s.global_position-forward*3.0
	await photo(g,"ski_belt",center+Vector3.UP*2.7-forward*.4,center+forward*.45)
	if not before:
		var snap:Dictionary=g.cabin.tracks.snapshot();var n:int=tracks.size()
		check(g.cabin.tracks.restore(snap) and g.cabin.tracks.samples.size()==n,"version 2 track data restores")
		var bad:Dictionary=snap.duplicate(true);bad.records[0][9]=7
		check(not g.cabin.tracks.restore(bad) and g.cabin.tracks.samples.size()==n,"invalid track kind rejected atomically")
		var legacy:Array=[]
		for r in snap.records.slice(0,5):
			var old:Array=r.slice(0,10);old[9]=1 if int(r[9])==2 else 0;legacy.append(old)
		check(g.cabin.tracks.restore(legacy) and g.cabin.tracks.samples.size()==5,"legacy v0.18 track array migration")
		check(g.cabin.tracks.restore(snap),"restore actual tracks after migration test")
		g.cabin.tracks.tick(2000.,1.)
		check(g.cabin.tracks.samples.is_empty() and g.cabin.tracks.tiles.is_empty(),"old tracks expire and tile nodes release under snowfall")
		check(g.cabin.tracks.restore(snap),"restore tracks after burial")
		var foot:Dictionary=g.cabin.footprints.snapshot();var old_prints:Array=[]
		for r in foot.records:
			var old:Array=r.slice(0,9);old.append(r[10]);old_prints.append(old)
		check(g.cabin.footprints.restore({"version":1,"clock":foot.clock,"records":old_prints}) and g.cabin.footprints.records.size()==old_prints.size(),"legacy footprint migration")
		check(g.cabin.footprints.restore(foot),"version 2 footprints restore")
		g.cabin.footprints.tick(900.,1.)
		check(g.cabin.footprints.records.is_empty() and g.cabin.footprints.tiles.is_empty(),"covered boots removed")
		# Saturation (not photo): repeat valid contacts in one tile; active draw
		# count and saved record count stay equal, not invisible phantom marks.
		g.cabin.tracks.restore([])
		for i in range(300):g.cabin.tracks.stamp(Vector3(1.+i*.0001,0.,1.),Vector3.UP,Vector3.FORWARD,0)
		var total:=0
		for t in g.cabin.tracks.tiles.values():total+=t.node.multimesh.visible_instance_count
		check(total==g.cabin.tracks.samples.size() and total==256 and g.cabin.tracks.overwrote==44,"bounded slot cap, saved count equals visible count")
		g.cabin.tracks.restore(snap);g.cabin.footprints.restore(foot)
	print("STAGE19_IMPRINTS ",tests-failed,"/",tests," game_checks=",g.qa_checks," game_failures=",g.qa_fails)
	await g.shutdown(failed+g.qa_fails)
