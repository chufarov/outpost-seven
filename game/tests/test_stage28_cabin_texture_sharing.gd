extends SceneTree
# Gather actual texture identities from the authored cabin resources held simultaneously,
# plus fixed-camera views from the real game. No changes to the game or asset lifetimes.
const ASSETS := ["cabin_shell","cabin_furniture_stage23_storage","entry_door","cupboard_door","map","blanket","stage23_kitchen_drawer"]
const FAMS := ["pine","floor","cloth","darkwood"]
var probe_only := false
var groups := {}
var checked := 0
var bad := 0
var texbytes := 0
var views := ""
var authored := {}
var holder:Node3D
func _initialize()->void:
	call_deferred("run")
func ck(value:bool,label:String)->void:
	checked+=1
	if not value:
		bad+=1
		push_error("STAGE28_TEXTURES "+label)
func summarize_assets()->void:
	holder=Node3D.new()
	root.add_child(holder)
	for a in ASSETS:
		var sc:=load("res://assets/%s.glb"%a) as PackedScene
		ck(sc!=null,a)
		if sc==null:continue
		var node:=sc.instantiate() as Node3D
		holder.add_child(node)
		for mi:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
			for i in mi.mesh.get_surface_count():
				var mat:=mi.get_active_material(i) as StandardMaterial3D
				if mat==null or mat.albedo_texture==null:continue
				var tex:=mat.albedo_texture
				var fname:=tex.resource_path.get_file().get_basename()
				var family:=""
				for f:String in FAMS:
					if fname.ends_with("_"+f):family=f;break
				if family=="":continue
				ck(tex.get_size()==Vector2(512,512),fname+" expected 512")
				if not groups.has(family):groups[family]={}
				if not authored.has(family):authored[family]={}
				authored[family][a]=true
				if groups[family].has(tex.get_rid()):continue
				var im:=tex.get_image()
				var size_bytes:=0
				if im!=null:
					size_bytes=im.get_data().size()
				texbytes+=size_bytes
				groups[family][tex.get_rid()]=true
				print("TEXTURE ",family," ",a," ",tex.resource_path," ",tex.get_width(),"x",tex.get_height()," rid=",tex.get_rid().get_id()," bytes=",size_bytes," mipmaps=",im.get_mipmap_count() if im!=null else -1)
	holder.visible=false
	var expected:={ "pine":6,"floor":2,"cloth":2,"darkwood":2 }
	var distinct:=0
	for fam in expected:
		var count:int=groups.get(fam,{}).size()
		var uses:int=authored.get(fam,{}).size()
		ck(uses==expected[fam],str(fam)+" family must remain represented by "+str(expected[fam])+" authored GLBs, saw "+str(uses))
		if not probe_only:ck(count==1,"shared RID for "+str(fam)+", got "+str(count))
		distinct+=count
		print("FAMILY ",fam," unique_rids=",count," models=",uses)
	print("TEXTURE_TOTAL unique=",distinct," resident_image_payload_bytes=",texbytes)
func scene_views()->void:
	holder.free()
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g)
	await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.cabin.sled.freeze=true;g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	g.cabin.weather.apply_phase(1,true);g.cabin.set_interior_light(true)
	var cam:=Camera3D.new();cam.fov=65;cam.near=.04;cam.far=1250.;g.add_child(cam);cam.make_current()
	if is_instance_valid(g.main_menu):g.main_menu.hide()
	# Stop autonomous simulation, keep the same warm fixtures and camera for each run.
	g.process_mode=Node.PROCESS_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(views)
	for s in [["kitchen",Vector3(1.7,1.58,1.2),Vector3(2.4,1.15,-1.7)],["bedroom",Vector3(-2.2,1.52,-.65),Vector3(-3.2,.72,-1.7)],["entry",Vector3(2.35,1.5,.67),Vector3(4.10,1.20,.68)]]:
		cam.global_position=s[1];cam.look_at(s[2],Vector3.UP)
		for i in 3:await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		ck(im!=null and not im.is_empty(),"rendered "+str(s[0]))
		if im!=null:ck(im.save_png(views.path_join(str(s[0])+".png"))==OK,"saved png")
	print("ENGINE_TEXTURE_MEM_USED ",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	print("STAGE28_TEXTURE_SHARING ",checked-bad,"/",checked)
	g.process_mode=Node.PROCESS_MODE_INHERIT
	await g.shutdown(0 if bad==0 else 1)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a=="--baseline-unsplit":probe_only=true
		if a.begins_with("--capture-dir="):views=a.trim_prefix("--capture-dir=")
	summarize_assets()
	if views.is_empty():
		holder.free()
		print("STAGE28_TEXTURE_SHARING ",checked-bad,"/",checked)
		quit(0 if bad==0 else 1)
	else:await scene_views()
