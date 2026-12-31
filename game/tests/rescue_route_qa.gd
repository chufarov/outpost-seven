extends RefCounted
# In-world test navigation positions are deterministic. All progression is via
# the same input/transaction entry point as the player, never assigned by QA.
static func approach(g:Node,p:Vector3,target:Vector3)->void:
	var q:=p
	q.y=g.cabin.surface.height_at(q.x,q.z)+.06
	g.player.position=q;g.player.velocity=Vector3.ZERO
	g.player.eye.position=Vector3(0,1.73,0)
	g.player.aim_at(target)
	await g.get_tree().physics_frame
	await g.get_tree().physics_frame
	g.player.aim_at(target)
static func action(g:Node,kind:String,expected:String,record:bool=true)->bool:
	var before:int=g.trace.size()
	g.send_action(kind)
	await g.wait_idle()
	g.send_action(kind,false)
	var ok:=false
	for entry in g.trace.slice(before):
		if str(entry).begins_with("contact:"+expected+":"):ok=true
	if record:g.check(ok,"rescue player input "+expected)
	return ok
static func bag(g:Node,expected:String)->bool:
	var t:Vector3=g.cabin.targets.bag.global_position
	for a in [0.,PI/2.,PI,PI*1.5]:
		await approach(g,t+Vector3(cos(a)*1.25,0,sin(a)*1.25),t)
		if g.ray_target()=="bag":break
	g.check(g.rescue.beside_bag(g.ray_target()),"rescue inventory near real secured vehicle bag")
	return await action(g,"interact",expected)
static func run(g:Node)->void:
	var r:OutpostLakeRescue=g.rescue
	r.ensure_scene()
	r.refresh()
	var n:int=g.qa_checks;var fails:int=g.qa_fails
	g.check(g.departure.gear.arrived and not g.departure.riding and r.stage==r.LOCATE,"arrived and rescue starts at locate")
	await approach(g,r.bank+Vector3(0,0,-.8),r.target_position()+Vector3(0,.1,0))
	g.check(g.resolve("primary","")=="" or not g.resolve("primary","").begins_with("rescue_"),"premature throw blocked")
	await action(g,"interact","rescue_locate")
	g.check(r.stage==r.REPORT,"victim discovery gated by view and position")
	await action(g,"radio","rescue_report")
	g.check(r.stage==r.FETCH_LINE,"radio before inventory retrieval")
	await bag(g,"rescue_fetch_line")
	g.check(r.stage==r.PREPARE and r.hand_name=="gear_throw","real equipment retrieved")
	await approach(g,r.bank+Vector3(0,0,-.8),r.opening)
	await action(g,"interact","rescue_prepare")
	g.check(r.stage==r.AIM,"prepared line from designated work area")
	g.player.aim_at(r.bank+Vector3(6,1,-7));await g.get_tree().physics_frame
	await action(g,"primary","rescue_throw")
	# A live file round trip during flight must not restore a new kit to the hand.
	var remaining:=r.flight_time
	g.save_game();g.restore_game()
	var flight_ok:=remaining>0. and is_equal_approx(remaining,r.flight_time) and r.flight_bag.visible and r.hand_name==""
	for i in range(90):await g.get_tree().physics_frame
	var landed:=r.flight_bag.position
	var miss_ok:=r.stage==r.AIM and r.attempts==1 and r.missed==1 and r.retrieval_steps==0 and r.flight_bag.visible and r.hand_name=="" and r.resolve("primary","")=="rescue_retrieve"
	for i in range(70):await g.get_tree().physics_frame
	g.check(flight_ok and miss_ok and r.flight_bag.position.is_equal_approx(landed) and r.retrieval_steps==0,"miss lands and stays; saving during flight cannot skip physical retrieval")
	var recovery_ok:=true
	for stroke in range(1,r.RETRIEVAL_STEPS+1):
		var contact:bool=await action(g,"primary","rescue_retrieve",false)
		recovery_ok=recovery_ok and contact
		if stroke==1:
			g.save_game();g.restore_game()
			recovery_ok=recovery_ok and r.retrieval_steps==1 and r.missed==1 and r.flight_bag.visible
		for i in range(25):await g.get_tree().physics_frame
		if stroke<r.RETRIEVAL_STEPS:
			recovery_ok=recovery_ok and r.retrieval_steps==stroke and r.flight_bag.visible and r.flight_bag.position.distance_to(r.flight_from)<landed.distance_to(r.flight_from)
			landed=r.flight_bag.position
	recovery_ok=recovery_ok and r.stage==r.PREPARE and r.retrieval_steps==-1 and not r.flight_bag.visible and r.resolve("primary","")!="rescue_throw"
	await approach(g,r.bank+Vector3(0,0,-.8),r.opening)
	var rearmed:bool=await action(g,"interact","rescue_prepare",false)
	g.check(recovery_ok and rearmed and r.stage==r.AIM and r.attempts==1 and r.missed==1,"three independent inputs, mid-retrieval save/load, and reprepare required before retry")
	await approach(g,r.bank+Vector3(0,0,-.8),r.target_position())
	await action(g,"primary","rescue_throw")
	for i in range(90):await g.get_tree().physics_frame
	g.check(r.stage==r.PULL and r.attempts==2 and r.missed==1,"camera-aimed second throw reaches victim")
	for i in range(4):await action(g,"primary","rescue_pull")
	g.check(r.pulls==4 and r.stage==r.PULL,"individual pulls advance without automatic completion")
	g.save_game();g.restore_game()
	g.check(r.stage==r.PULL and r.pulls==4,"mid-pull progress restored")
	for i in range(4):await action(g,"primary","rescue_pull")
	g.check(r.pulls==8 and r.stage==r.FETCH_WRAP,"victim reaches shore")
	await bag(g,"rescue_fetch_wrap")
	await approach(g,r.shore+Vector3(0,0,-1.15),r.target_position())
	await action(g,"interact","rescue_wrap")
	g.check(r.stage==r.FETCH_BEACON and r.wrapped.visible,"blanket action creates actual cover")
	await bag(g,"rescue_fetch_beacon")
	await approach(g,r.bank+Vector3(0,0,-.9),r.bank+Vector3.UP*.65)
	await action(g,"interact","rescue_beacon")
	g.check(r.stage==r.HANDOFF and r.beacon.visible,"beacon placed in game")
	# Wait for the physical drive, dismount and walk; never set the clock in QA.
	for i in range(ceili(r.TEAM_DELAY*Engine.physics_ticks_per_second)+30):
		if r.team_time>=r.TEAM_DELAY:break
		await g.get_tree().physics_frame
	g.check(r.team_time>=r.TEAM_DELAY and r.responders.size()==2,"team arrives with in-world characters")
	await approach(g,r.team_wait+Vector3(0,0,-1.1),r.team_wait+Vector3.UP*.9)
	await action(g,"interact","rescue_handoff")
	await bag(g,"rescue_repack")
	g.check(r.can_return() and not r.blocks_departure(),"return unlocked after handoff and repacking")
	g.save_game();g.restore_game()
	g.check(r.can_return() and r.events.has("victim_handed_off"),"completed operation and handoff persist")
	print("OUTPOST_RESCUE_QA ",g.qa_checks-n-(g.qa_fails-fails),"/",g.qa_checks-n," attempts=",r.attempts," missed=",r.missed," stage=",r.stage)
