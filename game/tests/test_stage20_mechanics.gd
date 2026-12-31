extends SceneTree
# Original physical solver drives the new visual linkages.
const Sled=preload("res://vehicles/snowmobile.gd")
var checked:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checked+=1
	if not ok:failed+=1;push_error("FAIL "+label)
	else:print("PASS ",label)
func ticks(n:int)->void:
	for i in range(n):await physics_frame
	await process_frame
func check_links(car:Node,label:String)->void:
	var v=car.suspension_visual
	check(v.struts.size()==2 and v.links.size()==4,label+" independent front link meshes")
	var e:=0.
	for i in range(2):
		var tr:Transform3D=v.struts[i].transform
		e=maxf(e,(tr*Vector3(0,-.5,0)).distance_to(v.lower_points[i]))
		e=maxf(e,(tr*Vector3(0,.5,0)).distance_to(v.upper_points[i]))
	check(e<.0001,label+" both strut ends at actual mount points")
	print("SUSPENSION_ENDPOINT_ERROR ",label," ",e," compression ",car.compression)
func run()->void:
	var ground:=StaticBody3D.new();ground.collision_layer=1;root.add_child(ground);ground.position=Vector3(0,-.2,0)
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(300,.4,300);c.shape=sh;ground.add_child(c)
	var car:=Sled.new();root.add_child(car);car.position=Vector3(0,.61,0);await ticks(120)
	check(car.contacts==4 and car.speed_ms<.12,"original support and parking stable")
	check(car.get_node_or_null("nr700_body_stage20")!=null and car.get_node_or_null("nr700_bar_stage20")!=null and car.get_node_or_null("nr700_ski_l_stage20")!=null and car.get_node_or_null("nr700_ski_r_stage20")!=null,"real new body bar and ski models in ordinary path")
	check(car.track_inst.multimesh.instance_count==48,"one bounded multi-mesh track")
	car.set_lamp(true);check(is_instance_valid(car.headlamp_lens) and car.headlamp_lens.emission_enabled and car.lamp.visible,"headlamp optical material follows real light")
	car.set_lamp(false);check(is_instance_valid(car.headlamp_lens) and not car.headlamp_lens.emission_enabled and not car.lamp.visible,"off switches beam and optics")
	check_links(car,"parked level")
	var first:=car.track_pose_at(0.);var last:=car.track_pose_at(car.TRACK_LENGTH)
	check(first.origin.distance_to(last.origin)<.00001 and first.basis.is_equal_approx(last.basis),"track loop exact period")
	for b in [car.TRACK_SPAN,car.TRACK_SPAN+car.TRACK_ARC,2.*car.TRACK_SPAN+car.TRACK_ARC,car.TRACK_LENGTH]:
		var a:=car.track_pose_at(b-.0001);var z:=car.track_pose_at(b+.0001)
		check(a.origin.distance_to(z.origin)<.001 and a.basis.x.distance_to(z.basis.x)<.001 and a.basis.y.distance_to(z.basis.y)<.005,"continuous track section boundary")
	var rev:=car.track_pose_at(-.12);var wrapped:=car.track_pose_at(car.TRACK_LENGTH-.12)
	check(rev.origin.distance_to(wrapped.origin)<.00001 and rev.basis.is_equal_approx(wrapped.basis),"correct reverse loop wrapping")
	var prev:float=car.track_phase
	await ticks(60)
	check(absf(car.track_phase-prev)<.01,"parked track phase remains stationary")
	car.tether=true;car.set_ignition(true);check(car.start_engine(),"original engine interlocks")
	car.parking=false;car.set_commands(1.,0.,.35);await ticks(240)
	check(car.speed_ms>4. and car.global_basis.y.dot(Vector3.UP)>.7,"actual acceleration and turn")
	check(car.track_phase!=prev and car.track_phase>=0 and car.track_phase<car.TRACK_LENGTH,"moving track phase bounded by physical loop")
	check_links(car,"moving level")
	car.safe_stop();await ticks(240);car.set_ignition(false)
	car.freeze=true;ground.rotation.x=.12;ground.rotation.z=.075;car.position=Vector3(0,.65,0);car.rotation=Vector3.ZERO;car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO;car.freeze=false
	await ticks(150)
	check(car.contacts>=2 and absf(float(car.compression[0])-float(car.compression[1]))>.0001,"independent actual support compression on cross-slope")
	check_links(car,"cross slope")
	check(car.global_basis.y.dot(Vector3.UP)>.8,"physical body stable after slope")
	if is_instance_valid(car.audio):car.audio.stop();car.audio.stream=null
	print("STAGE20_MECHANICS ",checked-failed,"/",checked)
	var deadline:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<deadline:await process_frame
	quit(failed)
