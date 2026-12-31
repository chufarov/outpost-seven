extends SceneTree
const Sled=preload("res://vehicles/snowmobile.gd")
var checks:=0
var fails:=0
var car:OutpostSnowmobile
var ground:StaticBody3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if ok:print("PASS ",msg)
	else:fails+=1;push_error("FAIL "+msg)
func frames(n:int)->void:
	for i in range(n):await physics_frame
func run()->void:
	ground=StaticBody3D.new();ground.collision_layer=1;root.add_child(ground);ground.position=Vector3(0,-.2,0)
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(300,.4,300);c.shape=sh;ground.add_child(c)
	car=Sled.new();root.add_child(car);car.position=Vector3(0,.61,0)
	await frames(120)
	print("REST ",car.position," contacts ",car.contacts," speed ",car.speed_ms," rotation ",car.rotation)
	check(car.contacts==4,"four suspension support points contact ground");check(car.position.y>.38 and car.position.y<.85 and car.speed_ms<.12,"stable parked support")
	check(not car.start_engine(),"ignition/tether guard");car.tether=true;car.set_ignition(true);check(car.start_engine(),"starter requires tether and ignition");check(not car.start_engine(),"no duplicate starter")
	car.set_commands(1,0,0);await frames(60);check(car.speed_ms<.2,"parking brake prevents acceleration");car.parking=false
	car.set_commands(1,0,0);await frames(300);print("FORWARD ",car.position," ",car.speed_ms," yaw ",car.rotation.y," tilt ",car.rotation)
	check(car.position.z>9 and car.speed_ms>4,"actual forward traction and displacement");check(car.speed_ms<=14,"speed bounded");check(absf(car.position.x)<1.8,"straight-line drift bounded");check(not car.set_reverse(true),"reverse rejected while moving")
	var yaw:=car.rotation.y;car.set_commands(.5,0,.8);await frames(120);print("TURN ",car.position," ",car.speed_ms," yaw ",car.rotation.y," tilt ",car.rotation)
	check(absf(wrapf(car.rotation.y-yaw,-PI,PI))>.12,"steer reacts to ski contact");check(car.global_basis.y.dot(Vector3.UP)>.7,"normal turn stays upright")
	car.set_commands(0,1,0);await frames(150);print("BRAKE ",car.position," ",car.speed_ms)
	check(car.speed_ms<.45,"service brake stops")
	check(car.set_reverse(true),"reverse permitted after stop");car.set_commands(.8,0,0);await frames(150);print("REVERSE ",car.forward_speed," ",car.speed_ms)
	check(car.forward_speed<-.5,"reverse actual motion");check(car.speed_ms<4.2,"reverse speed capped")
	car.safe_stop();await frames(150);car.parking=true;car.set_ignition(false);check(not car.engine_on,"ignition kills engine");check(car.speed_ms<.45,"safe stop")
	# Reposition between test cases, not during active gameplay.
	car.freeze=true;ground.rotation.x=.12;car.position=Vector3(0,.65,0);car.rotation=Vector3.ZERO;car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO;car.freeze=false;await frames(150);print("SLOPE_PARK ",car.position," ",car.speed_ms)
	check(car.speed_ms<.5,"parking hold on slope");check(car.contacts>=2 and car.global_basis.y.dot(Vector3.UP)>.8,"suspension settles on slope")
	car.set_ignition(true);car.tether=true;check(car.start_engine(),"restart on slope");car.set_reverse(false);car.parking=false;car.set_commands(.9,0,0);await frames(180);check(car.speed_ms>2,"traction on slope")
	var snap:=car.snapshot();check(car.restore(snap),"stable snapshot restored");check(car.parking and not car.engine_on and not car.tether,"restore disables unattended engine")
	check(is_finite(car.position.x) and is_finite(car.position.y) and is_finite(car.rotation.y),"finite physics state")
	if is_instance_valid(car.audio):car.audio.stop();car.audio.stream=null
	print("NR700_PHYSICS_RESULT ",checks-fails,"/",checks," physics_ticks=",Engine.physics_ticks_per_second)
	var deadline:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<deadline:await process_frame
	quit(fails)
