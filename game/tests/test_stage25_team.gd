extends SceneTree
# Isolated arrived-at-lake fixture; beacon, handoff and early repack enter by
# the same visible player input as the game. Timelines run on real physics ticks.
const QA=preload("res://tests/rescue_route_qa.gd")
const TEAM=preload("res://missions/day_01/rescue_team_scene.gd")
var passed:=0
var count:=0
func check(ok:bool,label:String)->void:
	count+=1
	if ok:passed+=1;print("PASS ",label)
	else:push_error(label)
func _init()->void:call_deferred("run")
func disk(d:Dictionary)->Dictionary:return JSON.parse_string(JSON.stringify(d))
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.save_path="user://convoy_phase_qa.json"
	g.state.bed=4;g.state.support_requested=true;g.state.call_ack=true;g.state.call_emitted=true;g.state.map_marked=true;g.state.call_pending=false
	for id in OutpostEquipment.WEAR:
		g.departure.gear.slots[id]="worn";g.departure.gear.secured[id]=true
	for id in OutpostEquipment.PACK:g.departure.gear.slots[id]="bag"
	g.departure.gear.slots.bag="rack_vehicle";g.departure.gear.strap_left=true;g.departure.gear.strap_right=true
	g.departure.gear.arrived=true
	var p:Vector3=g.cabin.surface.position_at(g.cabin.surface.length-53.)
	g.cabin.sled.position=p+Vector3.UP*.62;g.cabin.sled.rotation=Vector3.ZERO;g.cabin.sled.freeze=true
	g.player.active=true;g.player.position=p+Vector3(1,.1,0)
	g.alarm_sound.stop();g.refresh();g.rescue.ensure_scene()
	var r:OutpostLakeRescue=g.rescue
	var d:=r.snapshot();d.stage=r.SET_BEACON;d.pulls=r.PULL_STEPS;d.attempts=1;d.events=["victim_wrapped","beacon_retrieved"]
	check(r.restore(d),"load real stage immediately before beacon; no crew allocated")
	check(r.team_scene==null,"no crew or vehicle before their cue")
	await QA.approach(g,r.bank+Vector3(0,0,-.9),r.bank+Vector3.UP*.65)
	check(await QA.action(g,"interact","rescue_beacon",false),"activate real beacon by player input")
	var c:=r.team_scene;var v:=c.vehicle;var patient_id:=r.victim.get_instance_id()
	var dist0:=v.global_position.distance_to(r.bank)
	check(r.stage==r.HANDOFF and c.people.size()==2 and dist0>105. and v.lights,"distinct machine and two people approach from distant trail")
	check(v.seat_world(0).origin.distance_to(v.seat_world(1).origin)>.45 and r.responders[0].global_position.distance_to(v.global_position)<1.4,"both board real vehicle anchors")
	check(r.resolve("interact","rescue_team")!="rescue_handoff","handoff cannot be requested early")
	# Place player directly on this lane, prove vehicle yields without forcing
	# a dismount or pushing the character; then clear it.
	var body_pos:Vector3=v.global_position-v.global_basis.z*3.1
	await QA.approach(g,body_pos,v.global_position+Vector3.UP)
	var stop_time:=r.team_time;var stop_pos:=v.global_position
	for k in 15:await physics_frame
	check(absf(r.team_time-stop_time)<.001 and v.global_position.distance_to(stop_pos)<.015 and c.shell.collision_layer!=0,"convoy waits before a pedestrian, hull collidable")
	await QA.approach(g,r.bank+Vector3(2.5,0,-4),r.team_wait)
	var max_step:=0.;var min_clear:=INF;var max_clear_ground:=0.;var old_pos:=v.global_position
	var saved:=false;var was_off:=false
	for k in 1900:
		await physics_frame
		max_step=maxf(max_step,v.global_position.distance_to(old_pos));old_pos=v.global_position
		var loc:Vector3=v.to_local(g.cabin.sled.global_position)
		# closest side/bulk distance to the actual approximate footprint, not to the origin
		var sd:=Vector2(loc.x,loc.z).distance_to(Vector2(0.,clampf(loc.z,-1.23,4.52)))
		min_clear=minf(min_clear,sd)
		if k%15==0:max_clear_ground=maxf(max_clear_ground,absf(v.global_position.y-g.cabin.surface.height_at(v.global_position.x,v.global_position.z)))
		if r.team_time>7. and not saved:
			var pos:=v.global_position;var t:=r.team_time
			g.save_game();g.restore_game();saved=true
			check(absf(r.team_time-t)<.0001 and pos.distance_to(v.global_position)<.005 and c==r.team_scene,"disk save mid-arrival restores same motion, not another actor")
		if r.team_time>20. and r.team_time<22.:
			was_off=was_off or c.people[0].global_position.distance_to(v.seat_world(0).origin)>1.65
		if r.team_time>=r.TEAM_DELAY:break
	check(max_step<.38 and max_clear_ground<.16 and min_clear>1.45,"continuous arrival follows ground and clears parked snowmobile")
	check(was_off and r.team_time==r.TEAM_DELAY and r.events.count("team_arrived")==1 and c.people[0].global_position.distance_to(r.team_wait)<.1,"dismount, walk and only then handoff at actual person")
	await QA.approach(g,r.team_wait+Vector3(0,0,-1.1),r.team_wait+Vector3.UP*.9)
	check(await QA.action(g,"interact","rescue_handoff",false),"handoff is an explicit player action")
	var foot_start:=r.victim.global_position
	check(r.stage==r.REPACK and r.victim.visible and r.victim.get_instance_id()==patient_id and r.wrapped.visible,"same covered patient stays on bank after briefing")
	await QA.bag(g,"rescue_repack")
	check(r.stage==r.COMPLETE and r.can_return() and r.victim.visible and v.visible,"early repack unlocks return, does not delete rescue scene")
	await QA.approach(g,r.bank+Vector3(2.5,0,-4),r.team_wait)
	var followed:=false;var lift_seen:=false;var loaded:=false;var left:=false;var after_saved:=false;var max_jump:=0.;var last_patient:=r.victim.global_position;var saved_transfer:={}
	for k in 3000:
		await physics_frame
		if r.victim.visible:max_jump=maxf(max_jump,last_patient.distance_to(r.victim.global_position))
		last_patient=r.victim.global_position
		if r.transfer_time>4.8 and r.transfer_time<6.:
			lift_seen=lift_seen or r.victim.global_position.y>foot_start.y+.48
		if r.transfer_time>7. and not after_saved:
			var pos:=r.victim.global_position;var prev_clock:=r.transfer_time;saved_transfer=disk(r.snapshot());g.save_game();g.restore_game();after_saved=true
			print("CARRY_RESTORE before=",prev_clock," after=",r.transfer_time," delta_pos=",r.victim.global_position.distance_to(pos)," visible=",r.victim.visible)
			check(r.victim.visible and r.victim.get_instance_id()==patient_id and is_equal_approx(prev_clock,r.transfer_time) and r.victim.global_position.distance_to(pos)<.005,"save/load mid-carry preserves patient transform and crew")
		if r.transfer_time>TEAM.LOADED and r.transfer_time<TEAM.LEAVE:
			loaded=loaded or (r.victim.global_position.distance_to(c.bed_lee().origin)<.025 and c.vehicle.global_position.distance_to(c.bay.origin)<.05)
		if r.transfer_time>TEAM.LEAVE+4. and r.transfer_time<TEAM.GONE-4.:
			left=left or (v.global_position.distance_to(c.bay.origin)>18. and r.victim.visible and r.victim.global_position.distance_to(c.bed_lee().origin)<.03 and c.people[0].global_position.distance_to(v.global_position)<1.5)
		if not followed and r.transfer_time>=TEAM.GONE-2.5:
			followed=true;await QA.approach(g,c.exit_point+Vector3(10,0,1.5),c.exit_point+Vector3.UP*.7)
			for i in 200:await physics_frame
			check(r.victim.is_visible_in_tree() and v.is_visible_in_tree() and r.transfer_time<TEAM.GONE and v.global_position.distance_to(c.exit_point)<.025,"following beyond lake culling never removes the convoy in front of player")
			g.save_game();g.restore_game()
			check(r.victim.is_visible_in_tree() and r.victim.global_position.distance_to(c.bed_lee().origin)<.025,"save/restore at distant terminal preserves visible patient in sled")
			await QA.approach(g,r.bank+Vector3(2.5,0,-4),r.team_wait)
		if r.transfer_time>=TEAM.GONE:break
	print("CARRY_PHASE lift=",lift_seen," loaded=",loaded," away=",left," jump=",max_jump)
	check(lift_seen and loaded and left and max_jump<.38,"continuous lift, lowering on real pulk, remount and ride away with Lee")
	var dist1:=v.global_position.distance_to(r.bank)
	check(r.transfer_time==TEAM.GONE and dist1>185. and not v.visible and not r.victim.visible and not r.wrapped.visible and c.shell.collision_layer==0,"convoy only disappears off-site; collision disabled")
	check(r.events.count("team_loaded_lee")==1 and r.events.count("team_left_lake")==1 and r.events.count("victim_handed_off")==1,"events recorded once despite save/load")
	for bad in [-.5,TEAM.GONE+1.,NAN]:
		var broken:Dictionary=saved_transfer.duplicate(true);broken.transfer_time=bad
		check(not r.restore(broken) and r.transfer_time==TEAM.GONE,"reject invalid transfer clock without mutating completed state")
	var completed:=disk(r.snapshot())
	var old:=completed.duplicate(true);old.version=2;old.team_time=4.;old.erase("transfer_time")
	check(r.restore(old) and r.can_return() and r.transfer_time==TEAM.GONE and not v.visible,"v2 completed game does not replay evacuation")
	old.stage=r.HANDOFF
	check(r.restore(old) and r.team_time==r.TEAM_DELAY and v.visible and r.victim.visible,"v2 ready handoff stays ready")
	old.version=1;old.team_time=2.;old.erase("line")
	check(r.restore(old) and absf(r.team_time-TEAM.ARRIVED*.5)<.001,"v1 mid-arrival clock migrated proportionally")
	# Validate route clearance against the actual forest instances, not file
	# names or a theoretical route width. Include the rear part of the pulk.
	var min_forest:=INF;var min_opening:=INF
	for path in [c.incoming,c.outgoing]:
		for step in range(0,ceili(path.get_baked_length())+1):
			var tf:=c.road_transform(path,minf(float(step),path.get_baked_length()))
			for local_z in [-1.4,0.,2.2,4.52]:
				var hull:Vector3=tf*Vector3(0,0,local_z)
				min_opening=minf(min_opening,Vector2(hull.x-r.opening.x,hull.z-r.opening.z).length()-.60)
				for tree in g.cabin.forest_instances:
					var centre:Vector3=tree.transform.origin
					min_forest=minf(min_forest,Vector2(hull.x-centre.x,hull.z-centre.z).length()-float(tree.canopy)-.60)
	check(min_forest>0. and min_opening>2.2,"both routes clear real tree crowns and the unsafe aperture including trailer")
	check(r.restore(completed) and not v.engine_audio.playing,"return to off-site completed scene after old-save tests; distant engine silent")
	print("CONVOY_CLEARANCE crowns=",min_forest," opening=",min_opening)
	print("CONVOY_METRICS distance_start=",dist0," distance_exit=",dist1," max_step=",max_step," max_ground_error=",max_clear_ground," min_sled_clear=",min_clear," patient_step=",max_jump)
	print("STAGE25_TEAM ",passed,"/",count," upstream=",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(0 if passed==count and g.qa_fails==0 else 1)
