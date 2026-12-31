extends Node3D
class_name NathanBodyVisual
const DriverArmIK=preload("res://actors/driver_arm_ik.gd")
const RiderMotion=preload("res://actors/rider_motion.gd")
const FootLocomotion=preload("res://actors/foot_locomotion.gd")
# Imported, weighted Blender rig. No collision/logic duplication.
var source:Node3D
var skeleton:Skeleton3D
var groups:Array[MeshInstance3D]=[]
var bones:Dictionary={}
var base_rot:Dictionary={}
var base_pos:Dictionary={}
var rest_global:Dictionary={}
var rider_contacts:={"R":false,"L":false}
var foot_errors:Array[float]=[0.,0.]
var locomotion:=FootLocomotion.new()
var walking_player:OutpostPlayer
var walk_ik_pending:=false
var walk_foot_errors:Array[float]=[0.,0.]
var idle_seconds:=0.
var arm_swing_l:=0.
var arm_swing_r:=0.
var outfit:Dictionary={}
var right_busy:=false
var left_busy:=false
var both_busy:=false
var driving:=false
var driving_preview:=false
var worn_radio:Node3D
var worn_helmet:Node3D
var head_lamp_attachment:BoneAttachment3D
var rider_head_visible:=false
var display_body:=false
var stride:=0.
var body_heading:=0.
var heading_ready:=false
var reconstructed:=not "--legacy-character" in OS.get_cmdline_user_args()
var weather_materials:Array[ShaderMaterial]=[]
var garment_materials:Dictionary={}
var material_bindings:Dictionary={}
var animated_carriers:Array[String]=[]
var finger_axes:Dictionary={}
var finger_amounts:Dictionary={}
var last_finger_amounts:Dictionary={}
var weather_clock:=0.
var face_channels:Dictionary={}
var face_values:Dictionary={}
var blink_wait:=3.2
var blink_progress:=-1.
var blink_count:=0
var face_update_timer:=0.
var gaze_time:=0.


func _ready()->void:
	process_physics_priority=10;set_physics_process(false)
	var asset:=load("res://assets/nathan_body_stage15.glb" if reconstructed else "res://assets/nathan_body.glb") as PackedScene
	if asset==null:return
	source=asset.instantiate() as Node3D;add_child(source)
	collect(source)
	if skeleton==null:return
	for i in range(skeleton.get_bone_count()):
		var name:=String(skeleton.get_bone_name(i));bones[name]=i;base_rot[name]=skeleton.get_bone_pose_rotation(i);base_pos[name]=skeleton.get_bone_pose_position(i);rest_global[name]=skeleton.get_bone_global_pose(i)
	if reconstructed:
		setup_skin_materials()
		setup_character_materials()
		setup_finger_axes()
		setup_face_channels()
	for key in ["pelvis","spine","neck","head","upper_L","lower_L","hand_L","upper_R","lower_R","hand_R","thigh_L","shin_L","foot_L","thigh_R","shin_R","foot_R","hood_root","hood_tip"]:
		if bones.has(key):animated_carriers.append(key)
	if bones.has("spine"):
		var attach:=BoneAttachment3D.new();attach.bone_name="spine";skeleton.add_child(attach)
		var radio:=load("res://assets/gear_radio.glb") as PackedScene;worn_radio=radio.instantiate() as Node3D;attach.add_child(worn_radio);worn_radio.transform=skeleton.get_bone_global_pose(bones.spine).affine_inverse()*Transform3D(Basis(Vector3.UP,PI),Vector3(-.128,1.18,-.17));worn_radio.scale=Vector3.ONE*.80
	for mesh in groups:
		if String(mesh.name).begins_with("ShadowHead"):mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	update_outfit({})
	visible=false
func collect(n:Node)->void:
	if n is Skeleton3D:skeleton=n
	if n is MeshInstance3D:groups.append(n)
	for c in n.get_children():collect(c)
func update_outfit(slots:Dictionary)->void:
	outfit=slots.duplicate();update_meshes()
func worn(id:String)->bool:return outfit.get(id,"")=="worn"
func update_meshes()->void:
	if is_instance_valid(worn_radio):worn_radio.visible=worn("portable_radio")
	for mesh in groups:
		var name:=String(mesh.name)
		if name.begins_with("ShadowHead"):
			mesh.visible=not (name.contains("Hair") and worn("helmet"));continue
		var winter:=name.begins_with("Winter")
		if name.contains("Torso"):mesh.visible=(winter==worn("parka"))
		elif name.contains("Leg"):
			mesh.visible=(winter==worn("trousers")) and (not name.ends_with("_Tuck") or not worn("boot_l" if name.contains("_L") else "boot_r"))
		elif name.contains("Foot"):mesh.visible=(winter==worn("boot_l" if name.contains("_L") else "boot_r"))
		elif name.contains("Arm"):mesh.visible=(winter==worn("parka")) and ((driving and not (driving_preview and rider_contacts["L" if name.contains("_L") else "R"])) or (not both_busy and not (right_busy and name.contains("_R")) and not (left_busy and name.contains("_L"))))
		elif name.contains("Hand"):mesh.visible=(name.begins_with("Glove")==worn("glove_l" if name.contains("_L") else "glove_r")) and (not rider_contacts["L" if name.contains("_L") else "R"] if driving else (not both_busy and not (right_busy and name.contains("_R")) and not (left_busy and name.contains("_L"))))
func set_busy(on:bool)->void:
	if right_busy==on:return
	right_busy=on;update_meshes()
func rot(name:String,x:float,z:=0.)->void:
	if not bones.has(name):return
	skeleton.set_bone_pose_rotation(bones[name],base_rot[name]*Quaternion(Vector3.RIGHT,x)*Quaternion(Vector3.FORWARD,z))
func animate_pose(dt:float,player:OutpostPlayer,held:bool,left_held:=false)->void:
	visible=display_body
	if not visible or skeleton==null:stop_walking_ik();return
	if both_busy or driving:both_busy=false;driving=false;driving_preview=false;update_meshes()
	set_busy(held)
	if left_busy!=left_held:left_busy=left_held;update_meshes()
	if not player.active or player.kneeling or player.transition_remaining>0.:stop_walking_ik()
	else:walking_player=player;walk_ik_pending=true;if not is_physics_processing():set_physics_process(true)
	if not heading_ready:body_heading=player.rotation.y;heading_ready=true
	var delta_yaw:=angle_difference(body_heading,player.rotation.y)
	if absf(delta_yaw)>.6:body_heading=player.rotation.y-signf(delta_yaw)*.6
	body_heading=lerp_angle(body_heading,player.rotation.y,1.-exp(-(14. if player.actual_horizontal>.3 else 7.)*dt));rotation.y=angle_difference(player.rotation.y,body_heading)
	var amount:=clampf(player.actual_horizontal/1.5,0.,1.5)
	stride=lerpf(stride,amount,1.-exp(-12.*dt))
	idle_seconds+=dt
	var phase:=player.walk_phase
	# Opposition arm swing is driven by actual step cycle and smoothly decays on stop.
	var upper_target:=0.
	if locomotion.swing_index>=0:
		var f:=locomotion.feet[locomotion.swing_index]
		var t:=clampf(f.elapsed/f.duration,0.,1.);var e:=t*t*(3.-2.*t)
		upper_target=(1.-2.*e)*(.22+.10*clampf(locomotion.speed/3.5,0.,1.))*(1. if locomotion.swing_index==0 else -1.)
	arm_swing_l=lerpf(arm_swing_l,-upper_target,1.-exp(-13.*dt));arm_swing_r=lerpf(arm_swing_r,upper_target,1.-exp(-13.*dt))
	var crouch:=clampf((player.STAND_HEIGHT-player.stance_height)/(player.STAND_HEIGHT-player.CROUCH_HEIGHT),0.,1.)
	if bones.has("pelvis"):
		var hip:Vector3=base_pos.pelvis;hip.y-=.40*crouch;hip.z+=.06*crouch
		skeleton.set_bone_pose_position(bones.pelvis,hip)
	update_fingers(dt, .11 if held else .20, .17)
	var breath:=sin(idle_seconds*1.5)*.009*(1.-clampf(stride,0.,1.))
	rot("spine",-.14*crouch+breath,0.015*(arm_swing_r-arm_swing_l))
	for side in ["L","R"]:
		var ph:=phase+(PI if side=="R" else 0.)
		var swing:=sin(ph)*.30*stride
		rot("thigh_"+side,swing-.50*crouch)
		rot("shin_"+side,maxf(0.,-sin(ph))*.33*stride+.95*crouch)
		rot("foot_"+side,-maxf(0.,-sin(ph))*.20*stride-.45*crouch)
		if player.kneeling and crouch>.8:
			rot("thigh_"+side,-.92 if side=="L" else -.38);rot("shin_"+side,1.52 if side=="L" else 1.06);rot("foot_"+side,-.60 if side=="L" else -.45)
		rot("upper_"+side,(arm_swing_l if side=="L" else arm_swing_r)-.07*crouch)
		rot("lower_"+side,-.13-.08*stride)

func animate_seated(show_model:bool, for_driving:=false, preview:=false)->void:
	stop_walking_ik()
	visible=show_model;heading_ready=false
	if not visible or skeleton==null:return
	if not both_busy or driving!=for_driving or driving_preview!=preview:both_busy=true;driving=for_driving;driving_preview=preview;update_meshes()
	if bones.has("pelvis"):skeleton.set_bone_pose_position(bones.pelvis,base_pos.pelvis)
	rot("spine",-.38 if for_driving else -.14)
	for side in ["L","R"]:
		rot("thigh_"+side,-1.05);rot("shin_"+side,1.38);rot("foot_"+side,-.33);rot("upper_"+side,-.4);rot("lower_"+side,-.8)


func driver_shoulder(side:String)->Vector3:
	return skeleton.to_global(skeleton.get_bone_global_pose(bones["upper_"+side]).origin)

func align_driver_arm(side:String,wrist:Vector3)->float:
	var upper:int=bones["upper_"+side]
	var lower:int=bones["lower_"+side]
	var palm:int=bones["hand_"+side]
	var shoulder:=skeleton.get_bone_global_pose(upper).origin
	var target:=skeleton.to_local(wrist)
	var pole:=shoulder+Vector3(-.19 if side=="L" else .19,-.10,-.08)
	return DriverArmIK.solve(skeleton,upper,lower,palm,shoulder,target,pole,skeleton.get_bone_global_pose(palm).basis,skeleton.get_bone_global_pose(upper).basis,skeleton.get_bone_global_pose(lower).basis)


func set_rider_head_visible(on:bool)->void:
	if rider_head_visible==on:return
	rider_head_visible=on
	for mesh in groups:
		if String(mesh.name).begins_with("ShadowHead"):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if on and worn("helmet") and not is_instance_valid(worn_helmet) and bones.has("head"):
		var asset:=load("res://assets/gear_helmet.glb") as PackedScene
		if asset!=null:
			var attach:=BoneAttachment3D.new();attach.bone_name="head";skeleton.add_child(attach)
			worn_helmet=asset.instantiate() as Node3D
			attach.add_child(worn_helmet)
			worn_helmet.transform=(rest_global.head as Transform3D).affine_inverse()*Transform3D(Basis.IDENTITY,Vector3(0,1.63,-.045))
	if is_instance_valid(worn_helmet):worn_helmet.visible=on and worn("helmet")


func set_rider_contacts(right:bool,left:bool)->void:
	if rider_contacts.R==right and rider_contacts.L==left:return
	rider_contacts.R=right;rider_contacts.L=left;update_meshes()

func animate_rider_base(motion:RiderMotion,progress:float,preview:bool)->void:
	stop_walking_ik()
	visible=true;heading_ready=false
	if not both_busy or not driving or driving_preview!=preview:both_busy=true;driving=true;driving_preview=preview;update_meshes()
	# Reset every affected base bone before the final arm and leg solves.
	for key in animated_carriers:
		skeleton.set_bone_pose_position(bones[key],base_pos[key])
		skeleton.set_bone_pose_rotation(bones[key],base_rot[key])
	var t:=RiderMotion.segment(progress,.25,.95)
	update_fingers(1./60., .18+t*.34, .18+t*.34)
	rot("hood_root",motion.pitch*.12,motion.roll*.18)
	rot("hood_tip",motion.pitch*.18,motion.roll*.32)
	rot("spine",lerpf(-.08,motion.pitch,t),motion.roll*t)
	rot("neck",.14*t,-motion.roll*.30*t)
	var head:int=bones.head
	skeleton.set_bone_pose_rotation(head,base_rot.head*Quaternion(Vector3.UP,motion.head_yaw*t)*Quaternion(Vector3.RIGHT,-.08*t))
	for side in ["L","R"]:
		rot("thigh_"+side,-.85*t);rot("shin_"+side,1.18*t);rot("foot_"+side,-.33*t)
		rot("upper_"+side,-.40*t);rot("lower_"+side,-.70*t)

func arm_can_reach(side:String,wrist:Vector3)->bool:
	var shoulder:=driver_shoulder(side)
	var a:=skeleton.get_bone_rest(bones["lower_"+side]).origin.length()
	var b:=skeleton.get_bone_rest(bones["hand_"+side]).origin.length()
	return shoulder.distance_to(wrist)<=a+b-.003

func align_rider_leg(side:String,ankle:Vector3,foot_world_basis:Basis)->float:
	var thigh:int=bones["thigh_"+side]
	var shin:int=bones["shin_"+side]
	var foot:int=bones["foot_"+side]
	var hip:=skeleton.get_bone_global_pose(thigh).origin
	var target:=skeleton.to_local(ankle)
	# Knee raised forward and outside the chassis; ankle keeps sole plane.
	var pole:=hip+Vector3(-.44 if side=="L" else .44,-.06,-.57)
	var basis:=skeleton.global_basis.inverse()*foot_world_basis*(rest_global["foot_"+side] as Transform3D).basis
	return DriverArmIK.solve(skeleton,thigh,shin,foot,hip,target,pole,basis.orthonormalized(),skeleton.get_bone_global_pose(thigh).basis,skeleton.get_bone_global_pose(shin).basis)

func rider_lamp_transform()->Transform3D:
	var rest:Transform3D=rest_global.head
	var actual:=skeleton.get_bone_global_pose(bones.head)
	return skeleton.global_transform*actual*rest.affine_inverse()*Transform3D(Basis.IDENTITY,Vector3(0,1.755,-.12))


func stop_walking_ik()->void:
	if locomotion.initialized:locomotion.reset()
	walking_player=null;walk_ik_pending=false
	if is_physics_processing():set_physics_process(false)

func _physics_process(dt:float)->void:
	# Player CharacterBody3D has already moved in the physics frame.
	if not walk_ik_pending or not is_instance_valid(walking_player):return
	walk_ik_pending=false
	var player:=walking_player
	if not player.active or not player.is_on_floor() or player.kneeling:
		if locomotion.initialized:locomotion.reset()
		return
	locomotion.update(self,player,dt)
	var needed:=.027
	var stairs:=false
	# Lower pelvis for stance, preserving limb lengths instead of stretching.
	for i in range(2):
		var side:="L" if i==0 else "R"
		var top:int=bones["thigh_"+side]
		var mid:int=bones["shin_"+side]
		var end:int=bones["foot_"+side]
		var hip:=skeleton.get_bone_global_pose(top).origin
		var goal:=skeleton.to_local(locomotion.feet[i].ankle)
		if global_position.y-locomotion.feet[i].ground.y>.10:stairs=true
		var delta:=hip-goal
		var a:=skeleton.get_bone_rest(mid).origin.length()
		var b:=skeleton.get_bone_rest(end).origin.length()
		var horizontal:=Vector2(delta.x,delta.z).length()
		var vertical:=sqrt(maxf((a+b-.008)*(a+b-.008)-horizontal*horizontal,.005))
		needed=maxf(needed,delta.y-vertical+.006)
	needed=clampf(needed,.025,.34 if stairs else .24)
	locomotion.pelvis_drop=maxf(needed,lerpf(locomotion.pelvis_drop,needed,1.-exp(-13.*dt)))
	var hip_pos:=skeleton.get_bone_pose_position(bones.pelvis)
	hip_pos.y-=locomotion.pelvis_drop
	# Small weight shift over the supporting shoe, smoothly limited.
	if locomotion.swing_index>=0:
		var f:=locomotion.feet[locomotion.swing_index]
		hip_pos.x+=(.018 if locomotion.swing_index==0 else -.018)*sin(PI*clampf(f.elapsed/f.duration,0.,1.))
	if locomotion.speed<.06 and locomotion.swing_index<0:hip_pos.x+=sin(idle_seconds*.37)*.009
	skeleton.set_bone_pose_position(bones.pelvis,hip_pos)
	for i in range(2):
		var side:="L" if i==0 else "R"
		walk_foot_errors[i]=align_walk_leg(side,locomotion.feet[i].ankle,locomotion.feet[i].basis)
		locomotion.max_target_error=maxf(locomotion.max_target_error,walk_foot_errors[i])

func align_walk_leg(side:String,ankle:Vector3,foot_world_basis:Basis)->float:
	var thigh:int=bones["thigh_"+side]
	var shin:int=bones["shin_"+side]
	var foot:int=bones["foot_"+side]
	var hip:=skeleton.get_bone_global_pose(thigh).origin
	var target:=skeleton.to_local(ankle)
	var pole:=hip+Vector3(-.065 if side=="L" else .065,-.035,-.44)
	var basis:=skeleton.global_basis.inverse()*foot_world_basis*(rest_global["foot_"+side] as Transform3D).basis
	return DriverArmIK.solve(skeleton,thigh,shin,foot,hip,target,pole,basis.orthonormalized(),skeleton.get_bone_global_pose(thigh).basis,skeleton.get_bone_global_pose(shin).basis)


func attach_headlamp_visual(model:Node3D)->void:
	if not is_instance_valid(model) or not bones.has("head"):return
	if not is_instance_valid(head_lamp_attachment):
		head_lamp_attachment=BoneAttachment3D.new();head_lamp_attachment.bone_name="head";skeleton.add_child(head_lamp_attachment)
	model.reparent(head_lamp_attachment,false)
	var rest:Transform3D=rest_global.head
	# Helmet shell center z=-.045; its front is near -.205.
	# Headlamp strap wraps around that actual shell, not the camera.
	model.transform=rest.affine_inverse()*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1.20),Vector3(0,1.80,-.205))

func setup_finger_axes()->void:
	for side in ["L","R"]:
		var inward:=Vector3.RIGHT if side=="L" else Vector3.LEFT
		for finger in range(1,6):
			for segment in range(1,4):
				var key:="finger%d_%d_%s"%[finger,segment,side]
				if not bones.has(key):continue
				var index:int=bones[key]
				var basis:Basis=(rest_global[key] as Transform3D).basis
				var axis:=basis.y.normalized().cross(inward).normalized()
				if axis.length_squared()<.5:continue
				finger_axes[key]=basis.inverse()*axis
				last_finger_amounts[key]=-1.
func update_fingers(dt:float,left:float,right:float)->void:
	if finger_axes.is_empty():return
	for side in ["L","R"]:
		var amount:float=lerpf(float(finger_amounts.get(side,0.)),left if side=="L" else right,1.-exp(-12.*dt));finger_amounts[side]=amount
		for finger in range(1,6):
			for segment in range(1,4):
				var key:="finger%d_%d_%s"%[finger,segment,side]
				if not finger_axes.has(key):continue
				var bend:=amount*(.40 if finger==1 else (1.0 if segment==1 else 1.30 if segment==2 else .72))*(.91+.035*finger)
				if absf(float(last_finger_amounts[key])-bend)<.002:continue
				skeleton.set_bone_pose_rotation(bones[key],base_rot[key]*Quaternion(finger_axes[key],bend));last_finger_amounts[key]=bend
func setup_skin_materials()->void:
	# Same full-resolution source UV on head and both hands; one shared material per imported asset.
	var skin_albedo:=load("res://assets/character16_textures/skin_albedo_2k.jpg") as Texture2D
	var skin_normal:=load("res://assets/character16_textures/skin_normal_1k.png") as Texture2D
	var skin_rough:=load("res://assets/character16_textures/skin_roughness_1k.png") as Texture2D
	var done:Dictionary={}
	for mesh in groups:
		for i in range(mesh.mesh.get_surface_count()):
			var mat:=mesh.get_active_material(i) as StandardMaterial3D
			if mat==null or done.has(mat):continue
			done[mat]=true
			if mat.resource_name=="Nathan skin 34":
				mat.albedo_texture=skin_albedo;mat.normal_texture=skin_normal;mat.normal_enabled=true;mat.normal_scale=.85
				mat.roughness=1.;mat.roughness_texture=skin_rough;mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			elif mat.resource_name=="ShadowHead_Hair":
				mat.albedo_color=Color(.80,.75,.70,1.);mat.roughness=.82;mat.metallic_specular=.30
# Bind once, share texture resources and shader per garment/source. Distinct
# boot/glove instances may thaw independently; no per-frame mesh traversal.
func body_garment(name:String)->String:
	if name.begins_with("GloveHand_"):return "glove_l" if name.contains("_L_") else "glove_r"
	if name.begins_with("WinterFoot_"):return "boot_l" if name.contains("_L") else "boot_r"
	if name.begins_with("WinterLeg_"):return "trousers"
	if name.begins_with("WinterArm_") or name.begins_with("WinterTorso"):return "parka"
	return ""
func bind_weather_mesh(mesh:MeshInstance3D,garment:String)->void:
	if mesh.mesh==null or garment.is_empty():return
	for i in range(mesh.mesh.get_surface_count()):
		var source_mat:=mesh.get_active_material(i) as StandardMaterial3D
		if source_mat==null or source_mat.albedo_texture==null or source_mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
		var n:=String(source_mat.resource_name)
		if not ("Winter garment" in n or "Hood woven nylon" in n or "Expedition boots fitted" in n or "WinterGlove_BakedPBR" in n or "wrist adjustment webbing" in n or "insulated woven shell" in n or "knit wrist gaiter" in n or "rescue orange" in n or "Storm flap zipper textile" in n):continue
		var key:=garment+":"+str(source_mat.get_instance_id())
		if not material_bindings.has(key):
			var mat:=ShaderMaterial.new();mat.shader=preload("res://graphics/character_weather.gdshader");mat.set_shader_parameter("base_tex",source_mat.albedo_texture);mat.set_shader_parameter("base_color",source_mat.albedo_color);mat.set_shader_parameter("base_roughness",source_mat.roughness);mat.set_shader_parameter("use_normal",source_mat.normal_enabled and source_mat.normal_texture!=null)
			if source_mat.normal_texture!=null:mat.set_shader_parameter("normal_tex",source_mat.normal_texture)
			if source_mat.roughness_texture!=null and source_mat.ao_texture!=null and source_mat.roughness_texture==source_mat.ao_texture:
				mat.set_shader_parameter("orm_tex",source_mat.roughness_texture);mat.set_shader_parameter("use_orm",true)
			material_bindings[key]=mat;weather_materials.append(mat)
			if not garment_materials.has(garment):garment_materials[garment]=[]
			garment_materials[garment].append(mat)
		mesh.set_surface_override_material(i,material_bindings[key])
func setup_character_materials()->void:
	for mesh in groups:bind_weather_mesh(mesh,body_garment(String(mesh.name)))
func bind_weather_tree(node:Node,garment:String,split_sleeve:bool=false)->void:
	if not is_instance_valid(node):return
	if node is MeshInstance3D:
		bind_weather_mesh(node,"parka" if split_sleeve and "Sleeve" in String(node.name) else garment)
	for child in node.get_children():bind_weather_tree(child,garment,split_sleeve)
func weather_tick(dt:float,snow:float,wet:float,gear:OutpostEquipment=null)->void:
	weather_clock+=dt
	if weather_clock<.25:return
	weather_clock=0.
	for garment in garment_materials:
		var state:Dictionary=gear.weather_for(garment) if gear!=null else {"snow":snow,"wet":wet,"ice":0.}
		for mat:ShaderMaterial in garment_materials[garment]:
			mat.set_shader_parameter("snow_cover",state.snow);mat.set_shader_parameter("wetness",state.wet);mat.set_shader_parameter("ice_cover",state.ice)

func setup_face_channels()->void:
	for mesh in groups:
		if not String(mesh.name).begins_with("ShadowHead"):continue
		for i in range(mesh.get_blend_shape_count()):
			var name:=String(mesh.mesh.get_blend_shape_name(i))
			if not face_channels.has(name):face_channels[name]=[]
			face_channels[name].append([mesh,i])
func face_value(name:String,value:float)->void:
	if not face_channels.has(name) or absf(float(face_values.get(name,-1.))-value)<.002:return
	face_values[name]=value
	for item in face_channels[name]:item[0].set_blend_shape_value(item[1],value)
func face_tick(dt:float,cold:float,exertion:float)->void:
	# Visible external head only, zero continuous morph work in the walking first-person view.
	if not rider_head_visible or face_channels.is_empty():return
	blink_wait-=dt;gaze_time+=dt
	if blink_progress<0. and blink_wait<=0.:blink_progress=0.;blink_count+=1
	if blink_progress>=0.:
		blink_progress+=dt
		var t:=blink_progress;var v:=smoothstep(0.,.065,t)*(1.-smoothstep(.085,.20,t))
		face_value("eyeBlinkLeft",v);face_value("eyeBlinkRight",v*.97)
		if blink_progress>=.205:blink_progress=-1.;blink_wait=3.0+1.5*(.5+.5*sin(float(blink_count)*2.399));face_value("eyeBlinkLeft",0.);face_value("eyeBlinkRight",0.)
	face_update_timer+=dt
	if face_update_timer<.10:return
	face_update_timer=0.
	face_value("eyeSquintLeft",cold*.26);face_value("eyeSquintRight",cold*.23)
	face_value("browDownLeft",cold*.08);face_value("browDownRight",cold*.07)
	face_value("mouthPressLeft",exertion*.12);face_value("mouthPressRight",exertion*.10)
	# Small eye movements use the actual individual eye bones; the lid morphs remain separate.
	for side in ["L","R"]:
		var key:String="eye_"+str(side)
		if bones.has(key):skeleton.set_bone_pose_rotation(bones[key],base_rot[key]*Quaternion(Vector3.UP,sin(gaze_time*.83)*.035))
