extends SceneTree
# Measure actual stereo output from the player vehicle, not just gain knobs.
# No sample captured here is written to disk or represented as a new recording.
var errors:=0
var checks:=0
func _initialize()->void: call_deferred("run")
func ck(value:bool,text:String)->void:
	checks+=1
	if not value: errors+=1;push_error("FAIL "+text)
func wall(t:float)->void:
	var then:=Time.get_ticks_usec()+int(t*1e6)
	while Time.get_ticks_usec()<then: await process_frame
func capture(tap:AudioEffectCapture)->Vector3:
	tap.clear_buffer();await wall(.38)
	var n:=tap.get_frames_available()
	if n<1:return Vector3(-120.,-120.,0.)
	var pcm:=tap.get_buffer(n)
	var l:=0.;var r:=0.
	for frame in pcm:l+=frame.x*frame.x;r+=frame.y*frame.y
	return Vector3(linear_to_db(maxf(1e-8,sqrt(l/n))),linear_to_db(maxf(1e-8,sqrt(r/n))),n)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await physics_frame;await physics_frame
	var car=g.cabin.sled
	var listener:=AudioListener3D.new();car.add_child(listener)
	listener.position=car.audio.position+Vector3(-1.6,0,0)
	listener.make_current()
	var tap:=AudioEffectCapture.new();tap.buffer_length=1.5
	var bus:=AudioServer.get_bus_index("Engine");var slot:=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,tap,slot)
	await wall(.20);var off:=await capture(tap)
	car.tether=true;car.set_ignition(true)
	ck(car.start_engine(),"ordinary start conditions accepted")
	await wall(.8);var right:=await capture(tap)
	listener.rotate_y(PI);await wall(.24);var left:=await capture(tap)
	car.parking=false;car.set_commands(1.,0.,0.);await wall(1.0);var loaded:=await capture(tap)
	car.set_ignition(false);await wall(.55);var cut:=await capture(tap)
	for block in [off,right,left,loaded,cut]:ck(block.z>=6000.,"captured a real PCM block")
	ck(maxf(off.x,off.y)< -100. and maxf(cut.x,cut.y)< -100.,"off and after shutdown are silent on Engine bus")
	ck(right.y-right.x>2.5 and left.x-left.y>2.5,"turning beside the hood swaps dominant speaker")
	ck(maxf(loaded.x,loaded.y)>maxf(left.x,left.y)+4.,"actual traction under gas audibly exceeds idle")
	print("ENGINE26_PCM driver=",AudioServer.get_driver_name()," rate=",AudioServer.get_mix_rate()," off=",off," idle_R=",right," idle_L=",left," load=",loaded," stopped=",cut)
	AudioServer.remove_bus_effect(bus,slot)
	print("STAGE26_ENGINE_PCM ",checks-errors,"/",checks)
	await g.shutdown(0 if errors==0 else 1)
