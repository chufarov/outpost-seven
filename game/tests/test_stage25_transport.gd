extends SceneTree
# Crew-only visual, tested in a live Godot tree. No player controls or unwanted camera.
const Transport:=preload("res://world/rescue_transport25.gd")
var n:=0
var bad:=0
func ck(value:bool,label:String)->void:
	n+=1
	if not value:bad+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var t:=Transport.new();root.add_child(t);await process_frame
	ck(t.find_children("*","RigidBody3D",true,false).is_empty(),"no duplicate gameplay physics")
	ck(t.find_children("*","Camera3D",true,false).is_empty(),"no camera takes player focus")
	ck(t.track.multimesh.instance_count==48,"one instanced cycle")
	var cycle:=Transport.track_pose(0.).origin.distance_to(Transport.track_pose(Transport.BELT).origin)
	ck(cycle<.00001,"loop closes")
	var phase:=t.belt_phase;t.set_travel(3.,.1);ck(absf(t.belt_phase-phase-.3)<.0001 and t.engine,"travel drives track and engine")
	t.set_travel(-3.,.1);ck(absf(t.belt_phase)<.0001,"signed distance reverses track")
	t.set_travel(0.,.1);ck(not t.engine and not t.engine_audio.playing,"park stops sound")
	t.set_engine(true);ck(t.engine and t.engine_audio.playing,"independent idle")
	t.hide();ck(not t.engine_audio.playing,"hidden vehicle silent")
	t.show();t.set_lights(true);ck(t.lamp.visible and not t.lamp.shadow_enabled,"one unshadowed local lamp")
	ck(t.lens!=null and t.lens.emission_enabled,"actual front lens emits")
	t.set_lights(false);ck(not t.lamp.visible and not t.lens.emission_enabled,"lamp and lens extinguish")
	var src:=Transport.BODY.instantiate();var shared:=t.first_mesh(src);var active:=t.first_mesh(t.chassis.get_node("SharedBody"))
	ck(active.mesh==shared.mesh,"reuse original chassis geometry")
	var no_leak:=true
	for i in shared.mesh.get_surface_count():
		var m:=shared.mesh.surface_get_material(i) as StandardMaterial3D
		if m!=null and "clear optic" in m.resource_name.to_lower():no_leak=m!=t.lens
	ck(no_leak,"instance-local lens, does not alter player")
	src.free()
	var sled:=t.first_mesh(t.pulk);var bounds:=sled.get_aabb()
	ck(sled.mesh.get_surface_count()==6,"six trailer material batches")
	var tri:=0
	for i in sled.mesh.get_surface_count():tri+=int(sled.mesh.surface_get_array_index_len(i)/3)
	ck(tri>800 and tri<8000,"triangle budget")
	ck(bounds.position.z<1.46 and bounds.end.z>4.60 and bounds.size.x>.83,"towing ring, wide hull, rear sill")
	ck(bounds.position.y>=-.005 and bounds.position.y<.01 and bounds.end.y<.50,"runners contact ground; no stray geometry")
	t.global_transform=Transform3D(Basis(Vector3.UP,1.12),Vector3(-11,3,14))
	var s0:Vector3=t.to_local(t.seat_world(0).origin);var s1:Vector3=t.to_local(t.seat_world(1).origin)
	var patient:Vector3=t.to_local(t.patient_world().origin)
	ck(absf(s0.y-.885)<.001 and s1.z>s0.z+.50 and s1.z<1.17,"two seat anchors on existing vinyl")
	ck(patient.distance_to(Transport.PATIENT)<.001 and patient.z>2.42 and patient.z<4.48,"mattress anchor rotates with root")
	ck(t.patient_world().basis.z.dot(t.global_basis.z)>.999,"patient head is local -Z")
	ck(t.engine_audio.stream is AudioStreamWAV and t.engine_audio.max_distance<=100,"reused positional motor loop")
	t.set_engine(false);t.queue_free();await process_frame
	print("STAGE25_TRANSPORT ",n-bad,"/",n," pulk_triangles=",tri," materials=6 tread_instances=48")
	quit(0 if bad==0 else 1)
