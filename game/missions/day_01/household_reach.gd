extends RefCounted
## Physical presentation only: existing HouseholdController owns desired/open
## state, swept collisions, meal count and saves. No second animation player.
var id:=""
var act:=""
var elapsed:=0.
var contacted:=false
var committed:=false
var release_time:=0.
var food:Node3D
var food_home:=Transform3D.IDENTITY
var last_fit:=false
var missed_time:=0.
const REACH:=.28
const BITE:=1.00
const RELEASE:=.19
func active()->bool:return id!=""
func pose(g:Node)->HandPoseBlend:
	return g.departure.worn_pose if g.departure.gear.slots.glove_r=="worn" else g.departure.bare_pose
func begin(g:Node,item:String,action:String)->void:
	stop(g)
	if not g.body.reconstructed or not (action=="house_eat" or action.begins_with("house_open_") or action.begins_with("house_close_")):return
	if item!="fridge" and not item.begins_with("drawer_") and item!="breakfast":return
	# Keep the existing broad selection mode, but do not stretch a limb
	# across the room or bring food from a distant shelf to the camera.
	if g.player.camera.global_position.distance_to(g.cabin.targets[item].global_position)>.98:return
	if action=="house_eat":
		food=g.cabin.household_world.breakfast_plate.find_child("Sandwich",true,false) as Node3D
		if not is_instance_valid(food):return
		food_home=food.transform
	id=item;act=action;elapsed=0.;release_time=0.;committed=false;contacted=false;last_fit=false;missed_time=0.
func stop(g:Node)->void:
	if not active():return
	if is_instance_valid(food):food.transform=food_home
	food=null;id="";act="";last_fit=false;contacted=false;committed=false;release_time=0.
	if g.departure!=null:
		pose(g).surface.restore_pose()
		g.departure.refresh_stage09_pose()
func grip(g:Node,w:float)->bool:
	var part:Node3D;var local:Vector3;var axis:Vector3;var radius:float;var length:float
	if id=="fridge":
		part=g.cabin.household_world.fridge;local=Vector3(.505,.956,.087);axis=Vector3.UP;radius=.009;length=.135
	elif id.begins_with("drawer_"):
		part=g.cabin.household_world.drawers[id];local=Vector3(0,0,.043);axis=Vector3.RIGHT;radius=.0075;length=.112
	else:
		part=food;local=Vector3(.016,.018,.033);axis=Vector3.RIGHT;radius=.010;length=.043
	if not is_instance_valid(part):return false
	return pose(g).surface.track(g.player.camera,part.to_global(local),part.global_basis*axis,radius,length,w,g.cabin.targets.breakfast.global_position.y if id=="breakfast" else -INF)
func tick(g:Node,dt:float)->void:
	if not active():return
	if g.departure.riding or g.drag_id!="" or g.state.held!="" or g.departure.gear.held!="" or not g.player.active:
		stop(g);return
	elapsed+=dt
	var hand:HandPoseBlend=pose(g)
	g.hand.visible=true
	hand.request("PinchGrip" if act=="house_eat" else "DoorGrip",release_time<=0.,.23 if release_time<=0. else RELEASE)
	if release_time>0.:
		release_time+=dt
		grip(g,1.-smoothstep(0.,RELEASE,release_time))
		if release_time>=RELEASE:
			stop(g);g.animate_hand(false,"none")
		return
	if act=="house_eat" and contacted and not committed:
		# Smooth lift from the retained dish towards the player's mouth.
		var t:=smoothstep(.36,.88,elapsed)
		var home:Transform3D=food.get_parent_node_3d().global_transform*food_home
		var goal:Vector3=g.player.camera.to_global(Vector3(.035,-.095,-.19))
		food.global_position=home.origin.lerp(goal,t)+Vector3.UP*.065*sin(PI*t)
		food.global_basis=Basis(g.player.camera.global_basis.x.normalized(),-.22*t)*home.basis
	last_fit=grip(g,smoothstep(0.,REACH,elapsed))
	if not committed:
		if last_fit:contacted=true;missed_time=0.
		elif contacted:missed_time+=dt
		if act=="house_eat" and missed_time>.10:g.cancel_action();return
		# If the player walks away or looks away mid-gesture, cancel rather
		# than allowing an arm or loose object to teleport after the camera.
		if elapsed>=REACH+.12 and not contacted:
			if act=="house_eat":g.cancel_action();return
			# Broad mode still activates furniture remotely; never claim an
			# exact grip where the natural arm length cannot reach.
			stop(g);return
		if contacted and (elapsed>=BITE if act=="house_eat" else elapsed>=REACH+.04):
			committed=true;g.commit_action()
			if active() and act=="house_eat":
				stop(g)
		return
	var actual:float=g.household.fridge_fraction if id=="fridge" else float(g.household.drawer_fraction[id])
	var wanted:=1. if act.begins_with("house_open_") else 0.
	if is_equal_approx(actual,wanted) or elapsed>1.18 or not last_fit:release_time=.0001
