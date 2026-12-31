extends SceneTree
# Main.tscn and original samples; indoor/porch/step/snow tests use physics
# surface queries at the actual footprint coordinates in the authored scene.
var passed := 0
var count := 0
func _initialize()->void: call_deferred("run")
func ck(ok:bool,what:String)->void:
	count+=1
	if ok:passed+=1
	else: push_error("FAIL "+what)
func ticks(n:int)->void:
	for i in n: await physics_frame
	await process_frame
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await ticks(30)
	var car=g.cabin.sled
	var p:AudioStreamPlayer3D=car.audio
	var original:AudioStreamWAV=preload("res://audio/engine.wav")
	ck(p.get_parent()==car and p.position.z>.5 and p.bus==&"Engine","positional engine at hood routed to Engine")
	ck(not p.playing and p.stream!=original and p.stream.data==original.data and original.loop_mode==AudioStreamWAV.LOOP_DISABLED,"no playback while off; shared resource not mutated")
	ck(not car.start_engine(),"failed guarded start")
	await ticks(5);ck(not p.playing,"failed start stays silent")
	car.tether=true;car.set_ignition(true)
	ck(car.start_engine(),"real machine accepts start")
	await ticks(3);var onset:=p.pitch_scale
	await ticks(55);var idle_db:=p.volume_db;var idle_pitch:=p.pitch_scale
	ck(p.playing and idle_pitch>onset+.09 and idle_db> -23. and idle_db< -21.,"startup settles to stable idle")
	car.parking=false;car.set_commands(1.,0.,0.);await ticks(120)
	var pull_db:=p.volume_db;var pull_pitch:=p.pitch_scale
	ck(car.speed_ms>.7 and car.tractive_effort>.1 and pull_db>idle_db+5. and pull_pitch>idle_pitch+.25,"powered ride responds to real solver load")
	car.set_commands(0.,0.,0.);await ticks(75)
	ck(car.tractive_effort<.02 and p.volume_db < pull_db-5.,"coast loses load before machine stops")
	car.set_ignition(false);await ticks(4)
	ck(p.playing and p.volume_db<idle_db-4.,"finite wind-down tail after key-off")
	await ticks(30);ck(not p.playing,"unpowered sled does not idle")
	print("ENGINE26 onset_pitch=",onset," idle_pitch=",idle_pitch," load_pitch=",pull_pitch," idle_gain=",idle_db," loaded_gain=",pull_db)
	var floor_probe=preload("res://actors/foot_locomotion.gd").new()
	var mix=g.foot_mix
	ck(mix.voices.size()==2 and mix.voices[0].bus==&"Foley" and mix.voices[1].bus==&"Foley","two independent original contact voices")
	var sample_points:=[Vector3(0,.01,0),Vector3(0,.01,3.2),Vector3(5.15,.01,.5),Vector3(5.75,-.05,.5),Vector3(5.98,-.19,.5),Vector3(6.23,-.33,.5),Vector3(7.,-.60,.5)]
	var prior_l:=Vector3.ZERO
	var pre:int=g.cabin.footprints.records.size()
	for i in sample_points.size():
		var hit:Dictionary=floor_probe.ground_at(g.player,sample_points[i],0.)
		var expected:=&"wood" if i<6 else &"snow"
		ck(hit.get("ok",false) and hit.get("surface",&"")==expected,"real support material at "+str(sample_points[i])+": "+str(hit))
		if hit.get("ok",false):
			var side:=i%2
			g.apply_foot_contact({"position":hit.point,"normal":hit.normal,"forward":Vector3.FORWARD,"side":side,"surface":hit.surface})
			var player:AudioStreamPlayer3D=mix.voices[side]
			ck(player.stream.resource_path.contains(str(expected)+"_step_") and player.global_position.distance_to(hit.point)<.001 and player.playing,"proper sample for physical foot at "+str(hit.point))
			if side==0:prior_l=player.global_position
			else:ck(mix.voices[0].global_position.is_equal_approx(prior_l),"other landing did not teleport an existing voice")
			ck(g.cabin.footprints.records.size()==pre+(0 if i<6 else 1),"no phantom snow imprints on wood")
	for surface in [&"wood",&"snow"]:
		mix.bags[surface].clear();mix.last_take[surface]=-1
		var seen:Dictionary={};var previous:Resource=null;var clean:=true
		for i in 12:
			mix.plant({"surface":surface,"position":Vector3.ZERO,"side":i%2},1.6,false)
			var stream:Resource=mix.voices[i%2].stream
			if stream==previous or seen.has(stream):clean=false
			previous=stream;seen[stream]=true
			if i%4==3:
				if seen.size()!=4:clean=false
				seen.clear()
		ck(clean,"all four takes without adjacent duplicates over three bags: "+str(surface))
	var event:Dictionary={"position":Vector3.ZERO,"side":0,"surface":&"wood"}
	mix.plant(event,3.5,false);var strong:float=mix.voices[0].volume_db
	mix.plant(event,.6,true)
	ck(strong>mix.voices[0].volume_db+6.,"quiet crouched contact vs run")
	# End-to-end, keyboard movement, no manually submitted plant events.
	await g.qa_direct("stand","")
	var start:=Vector3(7.5,g.cabin.surface.height_at(7.5,.55)+.05,.55)
	g.player.position=start;g.player.rotation.y=PI/2.;g.player.reset_view()
	await ticks(55)
	for v in mix.voices:v.stop();v.stream=null
	var used_snow:=false;var used_wood:=false;var prints_before:int=g.cabin.footprints.records.size()
	Input.action_press("forward")
	for i in 145:
		await physics_frame
		for v in mix.voices:
			if not v.stream:continue
			var path:String=v.stream.resource_path
			if path.contains("snow_step_") and v.global_position.x>6.40:used_snow=true
			if path.contains("wood_step_") and v.global_position.x>4.5:used_wood=true
	Input.action_release("forward")
	ck(g.player.position.x<5.4 and g.player.position.y>-.11,"ordinary walk climbs the physical steps")
	ck(used_snow and used_wood,"IK landings actually change audible surface on ascent")
	var clean_deck:=true
	for i in range(prints_before,g.cabin.footprints.records.size()):
		var stamp:Array=g.cabin.footprints.records[i]
		var point:=Vector3(stamp[0],stamp[1],stamp[2])
		if point.x<6.39 and point.x>4.5 and absf(point.z-.55)<.48:clean_deck=false
	ck(clean_deck and g.cabin.footprints.records.size()>prints_before,"real crossing leaves snow marks only before wooden steps")
	mix.stop();ck(mix.voices[0].stream==null and not mix.voices[1].playing,"both foot samples released")
	print("STAGE26_DRIVE_FOLEY ",passed,"/",count)
	await g.shutdown(0 if passed==count else 1)
