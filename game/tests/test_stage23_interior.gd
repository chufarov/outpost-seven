extends SceneTree
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1;push_error("FAIL "+label)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.set_process(false);g.set_physics_process(false)
	var c:CabinWorld=g.cabin
	var furniture:=c.get_node_or_null("cabin_furniture_stage23")
	var rack:=c.get_node_or_null("stage23_drying_rack") as Node3D
	var shell:=c.get_node_or_null("stage23_shell_finish")
	check(furniture!=null and c.find_mesh(furniture)!=null,"versioned interior mesh loaded")
	check(rack!=null and rack.position.is_equal_approx(Vector3(3.02,.98,-1.92)),"drying rack positioned on actual counter")
	check(rack!=null and rack.find_children("*","CollisionObject3D",true,false).is_empty(),"rack does not change player collision routes")
	check(shell!=null and c.find_mesh(shell)!=null,"physical shell backing loaded")
	check(shell!=null and shell.find_children("*","CollisionObject3D",true,false).is_empty(),"shell finishing retains existing collisions")
	check(c.targets.faucet.position.is_equal_approx(Vector3(3.61,1.30,-2.10)),"faucet target unchanged")
	check(c.targets.sink.position.is_equal_approx(Vector3(3.61,1.05,-1.91)),"sink target unchanged")
	var stream:=c.sink_stream.mesh as CylinderMesh
	check(stream!=null and is_equal_approx(c.sink_stream.position.y+stream.height*.5,1.249) and is_equal_approx(c.sink_stream.position.y-stream.height*.5,.827),"actual stream extends from old nozzle to new basin")
	c.set_tap(true);check(c.sink_stream.visible,"existing water action turns stream on")
	c.set_tap(false);check(not c.sink_stream.visible,"existing water action turns stream off")
	print("STAGE23_INTERIOR ",tests-failures,"/",tests)
	await g.shutdown(0 if failures==0 else 1)
