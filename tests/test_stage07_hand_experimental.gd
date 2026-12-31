# Standalone experimental GLB test; run in isolated temporary Godot project.
extends SceneTree
var count:=0
var failures:=0
func check(ok:bool,label:String)->void:
	count+=1
	if ok:print("PASS ",label)
	else:failures+=1;push_error("FAIL "+label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var p:PackedScene
	if "--direct" in OS.get_cmdline_user_args():
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		var err:=doc.append_from_file("res://winter_right_view_stage07.glb",state)
		check(err==OK,"actual GLTFDocument parser loads binary")
		if err==OK:
			var generated:=doc.generate_scene(state)
			if generated!=null:
				p=PackedScene.new()
				var pack_err:=p.pack(generated)
				if pack_err!=OK:p=null
				generated.free()
	else:
		p=load("res://winter_right_view_stage07.glb") as PackedScene
	check(p!=null,"experimental GLB imports")
	if p==null:quit(1);return
	var a:=p.instantiate() as Node3D
	root.add_child(a)
	await process_frame
	var skeletons:=a.find_children("*","Skeleton3D",true,false)
	var sk:Skeleton3D=skeletons[0] as Skeleton3D if not skeletons.is_empty() else null
	check(sk!=null and sk.get_bone_count()==17,"17 anatomical hand/phalange bones")
	var glove:=a.find_child("Stage07_Continuous_Glove",true,false) as MeshInstance3D
	var sleeve:=a.find_child("Stage07_Continuous_Sleeve",true,false) as MeshInstance3D
	check(glove!=null and glove.mesh.get_surface_count()==2,"joined glove shell with distinct shell/palm materials")
	check(sleeve!=null and sleeve.mesh.get_surface_count()==3,"continuous sleeve shell and inner hem")
	check(a.find_child("FitReference_MakeHuman_right_hand",true,false)==null,"source reference not exported into runtime")
	var triangles:=0
	var textured:=0
	for m in a.find_children("*","MeshInstance3D",true,false):
		triangles+=m.mesh.get_faces().size()/3
		for i in range(m.mesh.get_surface_count()):
			var mat:=m.get_active_material(i) as StandardMaterial3D
			if mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null:textured+=1
	check(triangles>=18000 and triangles<=25000,"bounded triangles vs stage06")
	check(textured>=7,"photographic diffuse normal roughness channels imported")
	var ap:=a.find_child("AnimationPlayer",true,false) as AnimationPlayer
	check(ap!=null and ap.has_animation("RescueGrip"),"real grip animation imported")
	if ap!=null and sk!=null and ap.has_animation("RescueGrip"):
		var idx:=sk.find_bone("Index_2")
		check(idx>=0,"index phalange exists")
		if idx>=0:
			ap.play("RescueGrip");ap.seek(0.,true)
			var before:=sk.get_bone_pose_rotation(idx)
			ap.seek(ap.get_animation("RescueGrip").length*.485,true)
			check(before.angle_to(sk.get_bone_pose_rotation(idx))>.35,"actual phalange bend in animation")
	var clone:=p.instantiate() as Node3D;root.add_child(clone)
	var ss:=clone.find_child("Stage07_Continuous_Sleeve",true,false) as MeshInstance3D
	if ss!=null:ss.hide()
	check(ss!=null and sleeve!=null and not ss.visible and sleeve.visible,"independent sleeve visibility per instance")
	check(ss!=null and sleeve!=null and ss.mesh==sleeve.mesh,"mesh resources shared between instances")
	print("OUTPOST_STAGE07_EXPERIMENT_QA ",count-failures,"/",count," triangles=",triangles," textured_surfaces=",textured)
	clone.queue_free();a.queue_free();await process_frame;quit(1 if failures>0 else 0)
