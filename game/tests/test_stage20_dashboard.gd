extends SceneTree
# Read instrument state from the real vehicle after the real traction solver runs.
const Sled=preload("res://vehicles/snowmobile.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+what)
func ticks(n:int)->void:
	for i in range(n):await physics_frame
	await process_frame
func run()->void:
	var ground:=StaticBody3D.new();ground.collision_layer=1;root.add_child(ground);ground.position=Vector3(0,-.2,0)
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(300,.4,300);c.shape=sh;ground.add_child(c)
	var car:=Sled.new();root.add_child(car);car.position=Vector3(0,.61,0)
	await ticks(120)
	var d:=car.dashboard
	check(is_instance_valid(d) and d.get_child_count()==9,"physical LCD quad and eight labels")
	check(d.values.speed_kmh==0 and not d.values.engine and d.values.parking,"parked off vehicle readings")
	check(d.odometer_m<.05,"stationary distance not accumulating continuously")
	var before:=d.refresh_count
	await ticks(60)
	check(d.refresh_count-before>=7 and d.refresh_count-before<=10,"display updates around 8Hz rather than per frame")
	car.tether=true;car.set_ignition(true);check(car.start_engine(),"real engine start")
	car.set_lamp(true);await ticks(30)
	check(d.values.engine and d.values.lights and d.values.parking,"actual ignition/light/brake indications")
	car.parking=false
	car.set_commands(1.,0.,0.);var start:=car.position
	var initial:=d.odometer_m;await ticks(240)
	check(car.speed_ms>4. and absf(float(d.values.speed_kmh)-car.speed_ms*3.6)<4.,"display actual solver speed within refresh delay")
	check(d.values.throttle_percent>=90 and d.labels.gas.text.contains("100"),"display reports modeled gas fraction")
	check(d.odometer_m-initial>10. and absf((d.odometer_m-initial)-(car.position-start).slide(Vector3.UP).length())<.7,"odometer matches physically driven distance")
	car.set_commands(0.,1.,0.);await ticks(240)
	check(d.values.brake and d.values.speed_kmh<=2,"actual service braking")
	check(car.set_reverse(true),"physical reverse permitted stopped")
	car.set_commands(.7,0.,0.);var forward_odo:=d.odometer_m
	await ticks(180)
	check(car.forward_speed<-.5 and d.values.reverse and d.labels.gear.text=="R","reverse display verified in motion")
	check(d.odometer_m>forward_odo+.5,"odometer increases in reverse")
	car.safe_stop();await ticks(240);car.parking=true;car.set_ignition(false);car.tether=false;await ticks(20)
	var snap:=car.snapshot();var saved:float=d.odometer_m
	check(snap.has("odometer_m") and absf(float(snap.odometer_m)-saved)<.001,"snapshot contains measured odometer")
	var bad:=snap.duplicate();bad.odometer_m=-1.
	check(not car.restore(bad),"negative odometer rejected")
	check(car.restore(snap),"new snapshot accepted")
	await ticks(20);check(absf(d.odometer_m-saved)<.1 and not d.values.engine,"load preserves odometer and engine off")
	snap.erase("odometer_m")
	check(car.restore(snap) and is_zero_approx(d.odometer_m),"legacy save defaults safely")
	if is_instance_valid(car.audio):car.audio.stop();car.audio.stream=null
	print("STAGE20_DASHBOARD ",checks-fails,"/",checks)
	var deadline:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<deadline:await process_frame
	quit(fails)
