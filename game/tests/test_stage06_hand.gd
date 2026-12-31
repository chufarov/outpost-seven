extends SceneTree
var checks:=0
var failures:=0
func test(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS ",label)
	else:failures+=1;push_error("FAIL "+label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var packed:=load("res://assets/winter_right_view.glb") as PackedScene
	test(packed!=null,"real packed GLB")
	if packed==null:quit(1);return
	var n:=packed.instantiate() as Node3D
	root.add_child(n)
	await process_frame
	var sk:=n.find_child("Skeleton3D",true,false) as Skeleton3D
	if sk==null:
		for child in n.find_children("*","Skeleton3D",true,false):sk=child as Skeleton3D;break
	test(sk!=null,"actual skinned skeleton")
	test(sk!=null and sk.get_bone_count()==17,"17 bones including three per finger")
	var ms:=n.find_children("*","MeshInstance3D",true,false)
	var gloves:=0;var sleeves:=0;var triangles:=0;var textured:=0
	for m in ms:
		if "_Glove" in str(m.name):gloves+=1
		if "_Sleeve" in str(m.name):sleeves+=1
		triangles+=m.mesh.get_faces().size()/3
		var ma:=m.get_active_material(0) as StandardMaterial3D
		if ma!=null and ma.albedo_texture!=null and ma.normal_texture!=null and ma.roughness_texture!=null:textured+=1
	test(gloves>=9 and sleeves>=6,"independent shell and sleeve material pieces")
	test(triangles>=50000 and triangles<=80000,"mesh triangle budget")
	test(textured>=9,"photographic base color normal roughness actually imported")
	var player:=n.find_child("AnimationPlayer",true,false) as AnimationPlayer
	test(player!=null and player.has_animation("RescueGrip"),"authored grip animation")
	if sk!=null and player!=null and player.has_animation("RescueGrip"):
		player.play("RescueGrip");player.seek(0.,true)
		var idx:=sk.find_bone("Index_2")
		test(idx>=0,"separate index phalanx")
		if idx>=0:
			var before:=sk.get_bone_pose_rotation(idx)
			player.seek(player.get_animation("RescueGrip").length*.485,true)
			test(before.angle_to(sk.get_bone_pose_rotation(idx))>.4,"mechanically different grip pose")
	var clone:=packed.instantiate() as Node3D
	root.add_child(clone)
	var shell:=clone.find_child("PanelSet_03_Sleeve",true,false) as MeshInstance3D
	if shell!=null:shell.hide()
	test(shell!=null and not shell.visible and n.find_child("PanelSet_03_Sleeve",true,false).visible,"shelf sleeve visibility independent")
	test(shell!=null and shell.mesh==n.find_child("PanelSet_03_Sleeve",true,false).mesh,"shared mesh resource between instances")
	clone.queue_free();n.queue_free();await process_frame
	print("OUTPOST_STAGE06_HAND_QA ",checks-failures,"/",checks," triangles=",triangles," textured=",textured)
	quit(1 if failures else 0)
