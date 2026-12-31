extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if ok:print("PASS ",what)
	else:failures+=1;push_error("FAIL "+what)
func _initialize()->void:call_deferred("run")
func run()->void:
	var f:=SnowFootprints.new();root.add_child(f);await process_frame
	check(f.stamp_mesh!=null,"real Blender sole geometry imported")
	f.step(Vector3(1,0,1),Vector3.UP,Vector3.FORWARD)
	f.step(Vector3(1.19,0,.45),Vector3.UP,Vector3.FORWARD)
	check(f.records.size()==2 and f.tiles.size()==1,"bounded multi mesh tile and footprints")
	f.step(Vector3(-.2,0,.45),Vector3.UP,Vector3.FORWARD)
	check(f.tiles.size()==2 and f.records.size()==3,"crossing spatial tile boundary creates separate batch")
	var saved:=f.snapshot();f.tick(240.,1.0)
	check(f.transform_for(f.records[0]).basis.x.length()<.9,"gradual snow cover decreases footprint")
	check(f.restore(saved) and f.records.size()==3 and f.clock==0.,"saved footprints retained")
	f.tick(900.,1.0)
	check(f.records.is_empty(),"old footprints disappear under falling snow")
	var invalid:Dictionary=saved.duplicate(true);invalid.records[0][0]=2001
	check(not f.restore(invalid),"invalid footprint coordinate rejected")
	print("OUTPOST_FOOTPRINT_QA ",checks-failures,"/",checks)
	f.queue_free();await process_frame;quit(1 if failures else 0)
