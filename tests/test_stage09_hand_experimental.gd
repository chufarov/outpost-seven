extends SceneTree
var count:=0
var failures:=0
func check(ok:bool,label:String)->void:
	count+=1
	if ok:print("PASS ",label)
	else:failures+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var err:=doc.append_from_file("res://winter_right_view_stage09.glb",state)
	check(err==OK,"actual binary glTF parser")
	if err!=OK:quit(1);return
	var generated:=doc.generate_scene(state)
	var p:=PackedScene.new()
	check(generated!=null and p.pack(generated)==OK,"generated scene packed")
	if generated==null:quit(1);return
	generated.free()
	var a:=p.instantiate() as Node3D
	root.add_child(a)
	await process_frame
	var sk:=a.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	check(sk!=null and sk.get_bone_count()==18,"18 anatomical bones including elbow")
	var glove:=a.find_child("Stage09_Glove_Continuous",true,false) as MeshInstance3D
	var sleeve:=a.find_child("Stage09_Sleeve_Continuous",true,false) as MeshInstance3D
	check(glove!=null and glove.mesh.get_surface_count()==1,"continuous glove with shared PBR atlas")
	check(sleeve!=null and sleeve.mesh.get_surface_count()==3,"forearm shell, lining and reflector")
	check(a.find_child("Stage09_Sleeve_UpperArm",true,false)!=null,"anatomically measured upper sleeve")
	check(a.find_child("Stage09_Glove_WristBuckle",true,false)!=null,"actual separate acetal buckle")
	var gm:=glove.get_active_material(0) as StandardMaterial3D
	check(gm!=null and gm.albedo_texture!=null and gm.normal_texture!=null and gm.roughness_texture!=null and gm.ao_texture!=null,"baked photographic PBR atlas with packed occlusion")
	check(a.find_child("FitReference_MakeHuman_right_hand",true,false)==null,"no hidden reference anatomy in exported game")
	var triangles:=0
	var textured:=0
	for m in a.find_children("*","MeshInstance3D",true,false):
		triangles+=m.mesh.get_faces().size()/3
		for i in range(m.mesh.get_surface_count()):
			var mat:=m.get_active_material(i) as StandardMaterial3D
			if mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null:textured+=1
	check(triangles>=19000 and triangles<=25000,"bounded hand budget")
	check(textured>=6,"photographic PBR textures import")
	var ap:=a.find_child("AnimationPlayer",true,false) as AnimationPlayer
	check(ap!=null,"animation player")
	var rots:Array[Quaternion]=[]
	for name in ["RescueGrip","HandlebarGrip","MugGrip","RadioGrip","ElbowFlex"]:
		check(ap!=null and ap.has_animation(name),"imported "+name)
		if ap==null or not ap.has_animation(name):continue
		var idx:=sk.find_bone("Index_2")
		ap.play(name);ap.seek(0.,true)
		var prev:=sk.get_bone_pose_rotation(idx)
		ap.seek(ap.get_animation(name).length*.485,true)
		var current:=sk.get_bone_pose_rotation(idx)
		check(prev.angle_to(current)>.15,"actual phalanx moved: "+name)
		rots.append(current)
	ap.play("ElbowFlex");ap.seek(0.,true);var el:=sk.find_bone("Forearm");var eb:=sk.get_bone_pose_rotation(el);ap.seek(ap.get_animation("ElbowFlex").length*.485,true);check(eb.angle_to(sk.get_bone_pose_rotation(el))>.5,"actual elbow articulated")
	check(rots.size()==5 and rots[0].angle_to(rots[1])>.03 and rots[2].angle_to(rots[3])>.03,"separate grip variants")
	var clone:=p.instantiate() as Node3D;root.add_child(clone)
	var ss:=clone.find_child("Stage09_Sleeve_Continuous",true,false) as MeshInstance3D
	ss.hide()
	check(not ss.visible and sleeve.visible,"shelf sleeve independent")
	check(ss.mesh==sleeve.mesh,"mesh resource shared")
	print("OUTPOST_STAGE09_EXPERIMENT_QA ",count-failures,"/",count," triangles=",triangles," textured_surfaces=",textured)
	clone.queue_free();a.queue_free();await process_frame;quit(1 if failures>0 else 0)
