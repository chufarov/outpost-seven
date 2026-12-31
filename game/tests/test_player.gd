extends SceneTree
# Automated collision test, uses the actual player controller.
const P=preload("res://actors/player.gd")
var player:OutpostPlayer
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(result:bool,label:String)->void:
	checks+=1
	if result:print("PASS ",label)
	else:fails+=1;push_error("FAIL "+label)
func ticks(n:int)->void:
	for i in range(n):await physics_frame
func box(pos:Vector3,size:Vector3)->StaticBody3D:
	var b:=StaticBody3D.new();b.collision_layer=1;b.collision_mask=0;root.add_child(b);b.position=pos
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c);return b
func reset(pos:=Vector3.ZERO)->void:
	for a in ["forward","back","left","right","crouch","run","slow_walk","fast_walk","freelook"]:Input.action_release(a)
	player.position=pos;player.rotation=Vector3.ZERO;player.velocity=Vector3.ZERO;player.kneeling=false;player.eye.position=Vector3(0,1.735,0);player.eye.rotation=Vector3.ZERO;player.reset_view()
	await ticks(60)
func run()->void:
	box(Vector3(0,-.2,0),Vector3(40,.4,40))
	player=P.new();root.add_child(player);player.active=true;player.qa_no_camera_effects=true
	await ticks(60)
	check(player.is_on_floor(),"feet on floor")
	check(absf(player.eye.position.y-1.735)<.002,"standing eye height")
	var start:=player.position;Input.action_press("forward");await ticks(120);Input.action_release("forward");await ticks(60)
	var walk:=absf(player.position.z-start.z)
	check(walk>2.65 and walk<3.35,"normal 1.5 m/s, acceleration and braking")
	check(player.velocity.length()<.15,"stops without sliding")
	await reset()
	Input.action_press("forward");Input.action_press("right");await ticks(120);Input.action_release("forward");Input.action_release("right");await ticks(60)
	var diagonal:=Vector2(player.position.x,player.position.z).length()
	check(diagonal<=walk*1.03 and diagonal>=walk*.78,"diagonal no speed boost")
	await reset()
	player.look_mode=0;player.look_delta(Vector2(100,0));check(absf(player.rotation.y+.22)<.0001,"raw relative mouse, no delta")
	player.look_delta(Vector2(100000,-100000));check(absf(player.eye.rotation.x-deg_to_rad(85))<.0001,"upward limit")
	player.look_delta(Vector2(0,200000));check(absf(player.eye.rotation.x+deg_to_rad(88))<.0001,"downward limit")
	player.eye.rotation.x=0;player.invert_y=true;player.look_delta(Vector2(0,20));check(player.eye.rotation.x>0,"invert vertical");player.invert_y=false
	var yaw:=player.rotation.y;player.look_delta(Vector2(400,0),true);check(absf(player.rotation.y-yaw)<.0001 and absf(player.free_yaw)>.5,"free look leaves body yaw unchanged")
	await ticks(90);check(absf(player.free_yaw)<.01,"free look smoothly returns")
	await reset()
	Input.action_press("crouch");await ticks(30)
	check(absf(player.capsule.height-1.16)<.005 and player.eye.position.y<1.10,"crouch physical capsule and eye")
	var ceiling:=box(Vector3(0,1.54,0),Vector3(1,.25,1));await ticks(3);Input.action_release("crouch");await ticks(60)
	check(player.capsule.height<1.4 and player.crouched,"ceiling prevents standing")
	ceiling.queue_free();await ticks(70);check(absf(player.capsule.height-1.85)<.005 and not player.crouched,"stand after obstruction removed")
	await reset()
	var step:=box(Vector3(0,.12,-1.7),Vector3(2,.24,1.2));await ticks(3)
	Input.action_press("forward");await ticks(120);Input.action_release("forward");await ticks(20)
	check(player.position.z<-2.0,"step up traverses 24cm threshold")
	check(absf(player.position.y)<.04 or absf(player.position.y-.24)<.04,"step down stable feet")
	step.queue_free();await ticks(4);await reset()
	var wall:=box(Vector3(0,.7,-1.5),Vector3(3,1.4,.4));await ticks(3)
	Input.action_press("forward");await ticks(150);check(player.position.z> -1.32 and player.position.y<.03,"cannot climb high wall")
	check(player.actual_horizontal<.04,"no footstep displacement while blocked")
	Input.action_release("forward");wall.queue_free()
	print("PLAYER_RESULT ",checks-fails,"/",checks," walk=",walk," diagonal=",diagonal," physics=",Engine.physics_ticks_per_second)
	quit(fails)
