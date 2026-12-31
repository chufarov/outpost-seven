extends RefCounted
class_name DepartureController
const DriverArmIK=preload("res://actors/driver_arm_ik.gd")
const CameraRig=preload("res://vehicles/ride_camera_rig.gd")
const RiderMotion=preload("res://actors/rider_motion.gd")
const Gear=preload("res://missions/day_01/equipment_state.gd")
const InputProfile=preload("res://interactions/interaction_profile.gd")
var game:Node
var cabin:CabinWorld
var gear:=Gear.new()
var riding:=false
var mount_remaining:=0.
var mount_origin:=Transform3D.IDENTITY
const MOUNT_SECONDS:=1.6
const EXIT_SECONDS:=1.25
var exit_remaining:=0.
var exit_position:=Vector3.ZERO
var exit_origin:=Transform3D.IDENTITY
var exit_fov:=88.
var mount_stand:=Vector3.ZERO
var mount_yaw:=0.
var mount_side:=1.
var exit_side:=1.
var rider_motion:=RiderMotion.new()
const VIEW_SECONDS:=.65
var third_person:=true
var camera_rig:=CameraRig.new()
var view_remaining:=0.
var view_origin:=Transform3D.IDENTITY
var view_start_fov:=88.
var ride_view_key:=KEY_B
var mount_start_fov:=88.
var start_hold:=false
var start_elapsed:=0.0
var manual_start:=false # E can still select the detailed sequence for this ride.
var reverse_armed:=false # S must first brake to a complete stop, be released, then pressed.
var back_reverse_active:=false # Reverse with S, distinct from legacy/manual V + W.
var reverse_forward_pending:=false # Braking in reverse never changes direction while moving.
var reverse_recent_mode:=0
var stop_request:=0 # 0 none, 1 park, 2 park and safely dismount.
var look_yaw:=0.0
const RIDE_CENTER_PITCH:=-1.08
var look_pitch:=RIDE_CENTER_PITCH
var driver_arm_error:Array[float]=[0.,0.]
var driver_palm_pose:=Transform3D.IDENTITY
var driver_right_rig:Skeleton3D
var driver_rigs:Array[Skeleton3D]=[null,null]
var driver_palms:Array[Transform3D]=[Transform3D.IDENTITY,Transform3D.IDENTITY]
var driver_upper_refs:Array[Basis]=[Basis.IDENTITY,Basis.IDENTITY]
var driver_lower_refs:Array[Basis]=[Basis.IDENTITY,Basis.IDENTITY]
var driver_upper_basis:=Basis.IDENTITY
var driver_lower_basis:=Basis.IDENTITY
var blocked_until_release:=false
var grip_timer:=0.0
var nav_progress:=0.0
var qa_override:=false
var gear_glove:Node3D
var ride_hands:Array[Node3D]=[]
var stage09_pose_key:=""
var worn_pose:=HandPoseBlend.new()
var bare_pose:=HandPoseBlend.new()
var left_worn_pose:=HandPoseBlend.new()
var left_bare_pose:=HandPoseBlend.new()
var left_gear_glove:Node3D
const NAMES={"trousers":"Утеплённые брюки","boot_l":"Левый ботинок","boot_r":"Правый ботинок","parka":"Парка","portable_radio":"Нагрудная рация","helmet":"Шлем","glove_l":"Левая перчатка","glove_r":"Правая перчатка","bag":"Сумка","throw_kit":"Спасательный комплект","thermal":"Теплоизоляционный пакет","beacon":"Маяк","bag_open":"Закрыть сумку","strap_left":"Левый ремень","strap_right":"Правый ремень"}
func setup(g:Node)->void:
	game=g;cabin=g.cabin
	ride_view_key=InputProfile.register_vehicle_defaults()
	gear_glove=cabin.asset(cabin.right_hand_asset(),Vector3(0,-.013,-.012),game.hand);gear_glove.name="WornGlove";gear_glove.visible=false
	if cabin.stage09_hand_preview:
		worn_pose.setup(gear_glove);bare_pose.setup(game.hand.get_node_or_null("hand_right"))
		if is_instance_valid(game.left_hand):
			left_gear_glove=cabin.asset(cabin.right_hand_asset(),Vector3(0,-.013,-.012),game.left_hand);left_gear_glove.name="WornLeftGlove";left_gear_glove.visible=false;left_worn_pose.setup(left_gear_glove);left_bare_pose.setup(game.left_hand.get_node_or_null("hand_left"))
	for side in [-1,1]:
		var right_preview:bool=cabin.stage09_hand_preview or (cabin.right_hand_preview() and side<0) # Driver camera is rotated 180 degrees relative to the chassis.
		var h:=cabin.asset(cabin.right_hand_asset() if right_preview else "gear_glove_1",Vector3(side*.37,.005,-.132),cabin.sled.bar);h.rotation.y=PI;h.scale.x=-1. if side>0 else 1.;h.visible=false;ride_hands.append(h)
		if right_preview:
			# Until the seated shoulder/elbow rig is made, display the glove only; never show a detached cut sleeve.
			if cabin.stage09_hand_preview:
				h.position=Vector3(side*.37,.043,-.104)
				pose_stage09_grip(h,"HandlebarGrip",true)
				var rig:=h.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
				var i:=0 if side<0 else 1
				driver_rigs[i]=rig;driver_palms[i]=rig.get_bone_global_pose(rig.find_bone("Palm"));driver_upper_refs[i]=rig.get_bone_global_pose(rig.find_bone("UpperArm")).basis;driver_lower_refs[i]=rig.get_bone_global_pose(rig.find_bone("Forearm")).basis
				if i==0:driver_right_rig=rig;driver_palm_pose=driver_palms[i];driver_upper_basis=driver_upper_refs[i];driver_lower_basis=driver_lower_refs[i]
			else:cabin.show_stage06_sleeve(h,false);pose_stage06_grip(h,true)
	refresh()

func realistic_mode()->bool:
	return game.interaction_profile.vehicle_mode==1

func detailed_start()->bool:
	return realistic_mode() or manual_start

func key_text(action:String)->String:
	return InputProfile.action_text(action)

func reset_direction_input()->void:
	reverse_armed=false;back_reverse_active=false;reverse_forward_pending=false

func sync_vehicle_preferences()->void:
	var mode:int=game.interaction_profile.vehicle_mode
	if mode==reverse_recent_mode:return
	reverse_recent_mode=mode;reset_direction_input();manual_start=false
	if mode==0 and riding and cabin.sled.reverse:back_reverse_active=true
	start_hold=false;start_elapsed=0.;blocked_until_release=true

# Once the chapter is closed, the completed mission no longer requires cargo.
# Wearable safety checks and loose-load restrictions remain the same.
func post_chapter()->bool:
	return game.evening!=null and game.evening.complete
func ready_for_current_trip()->bool:
	return gear.ready_to_ride() if game.state.support_requested and not post_chapter() else gear.ready_to_drive_free()
func can_remove_freely()->bool:
	return not gear.returned or post_chapter()

func resolve(kind:String,id:String)->String:
	if riding:return "!Сначала остановитесь и слезьте."
	if game.state.bed<4:return ""
	if gear.pending_secure!="" and kind=="interact":return "gear_secure"
	if gear.held!="":
		if kind=="primary" and gear.held in Gear.WEAR:return "gear_wear"
		if gear.held in Gear.PACK and kind in ["interact","place"] and id=="bag" and gear.bag_open:return "gear_pack"
		if gear.held=="bag" and kind=="place" and id=="cargo_rack":return "gear_load"
		if kind=="place" and id in ["gear_bench","bag","counter","desk","sill"]:return "gear_return"
		return "!Завершите действие с предметом: "+str(NAMES.get(gear.held,gear.held))
	if id in ["mount","mount_right"] and kind=="place":
		if not ready_for_current_trip():return "!Для безопасного выезда подготовьте экипировку и закрепите груз."
		if not gear.dash_cleared and not game.legacy_route_test():return "!Сначала очистите приборную панель."
		if cabin.sled.speed_ms>.5:return "!Машина движется."
		return "gear_mount"
	if id=="gear_bench" and kind=="interact" and gear.held=="" and game.state.held=="" and can_remove_freely() and gear.remove_next()!="":return "gear_remove_free"
	if id=="bag" and kind=="primary" and gear.held=="" and gear.slots.bag=="rack":return "gear_bag_close" if gear.bag_open else "gear_bag_open"
	if id in ["strap_left","strap_right"] and kind=="primary":
		if gear.slots.bag!="rack_vehicle":return "!Сначала установите сумку на багажник."
		return "gear_unstrap_left" if id=="strap_left" and gear.strap_left else "gear_unstrap_right" if id=="strap_right" and gear.strap_right else "gear_strap_left" if id=="strap_left" else "gear_strap_right"
	if not gear.slots.has(id):return ""
	if game.state.held!="":return "!Сначала освободите руку."
	if kind!="interact":return ""
	if id=="bag":
		if gear.slots.bag=="rack_vehicle":return "!Сначала отпустите оба ремня." if gear.strap_left or gear.strap_right else "gear_pick"
		if gear.bag_open:return "gear_bag_close"
		if not gear.packed():return "gear_bag_open"
		return "gear_pick"
	if gear.slots[id]=="worn":return "!Предмет уже надет."
	if gear.slots[id]=="bag":return "gear_pick" if gear.bag_open and gear.slots.bag=="rack" else "!Откройте сумку на скамье."
	if id in ["boot_l","boot_r"] and not gear.secured.get("trousers",false):return "!Сначала наденьте и закрепите брюки."
	if id in ["portable_radio","helmet"] and not gear.secured.get("parka",false):return "!Сначала наденьте парку."
	return "gear_pick"
func commit(action:String,id:String)->void:
	match action:
		"gear_pick":gear.held=id;gear.slots[id]="hand"
		"gear_wear":
			if gear.held in Gear.WEAR:gear.pending_secure=gear.held;gear.slots[gear.held]="worn";gear.held=""
		"gear_secure":
			if gear.pending_secure!="":gear.secured[gear.pending_secure]=true;game.message(str(NAMES[gear.pending_secure])+" закреплено.");gear.pending_secure=""
		"gear_bag_open":gear.bag_open=true;game.message("Сумка открыта. Уложите три предмета.")
		"gear_bag_close":gear.bag_open=false
		"gear_pack":gear.slots[gear.held]="bag";gear.held=""
		"gear_return":gear.slots[gear.held]="rack";gear.held=""
		"gear_load":gear.slots.bag="rack_vehicle";gear.held="";gear.strap_left=false;gear.strap_right=false
		"gear_strap_left":gear.strap_left=true
		"gear_strap_right":gear.strap_right=true
		"gear_unstrap_left":gear.strap_left=false
		"gear_unstrap_right":gear.strap_right=false
		"gear_remove_free":
			var item:=gear.remove_next()
			if item!="":
				gear.slots[item]="hand";gear.held=item;gear.secured.erase(item);game.message(str(NAMES[item])+" снято.")
		"gear_mount":mount()
	refresh()
func refresh()->void:
	if not is_instance_valid(game.hand):return
	for id in gear.slots:
		var obj:Node3D=cabin.objects[id];var slot:String=gear.slots[id]
		if slot=="hand":
			if obj.get_parent()!=game.hold:obj.reparent(game.hold,false)
			obj.position=Vector3(-.06,-.10,-.04);obj.rotation=Vector3.ZERO;obj.visible=true;cabin.set_target_enabled(id,false)
		elif slot=="rack_vehicle":
			if obj.get_parent()!=cabin.sled:obj.reparent(cabin.sled,false)
			obj.position=Vector3(0,.07,-1.21);obj.rotation=Vector3.ZERO;obj.visible=true;cabin.set_target_enabled(id,true)
		elif slot=="worn":
			if obj.get_parent()!=cabin:obj.reparent(cabin,false)
			obj.visible=false;cabin.set_target_enabled(id,false)
		elif slot=="bag":
			if obj.get_parent()!=cabin:obj.reparent(cabin,false)
			if gear.bag_open and gear.slots.bag=="rack":
				var idx:int=Gear.PACK.find(id);obj.position=cabin.gear_initial.bag+Vector3(-.12+.13*idx,.20,.02);obj.visible=true;cabin.set_target_enabled(id,true)
			else:obj.visible=false;cabin.set_target_enabled(id,false)
		else:
			if obj.get_parent()!=cabin:obj.reparent(cabin,false)
			obj.position=cabin.gear_initial[id];obj.rotation=Vector3.ZERO;obj.visible=true;cabin.set_target_enabled(id,true)
	cabin.set_target_enabled("gear_bench",gear.held!="" or (gear.remove_next()!="" and can_remove_freely()))
	cabin.set_target_enabled("cargo_rack",gear.held=="bag")
	cabin.set_target_enabled("strap_left",gear.slots.bag=="rack_vehicle")
	cabin.set_target_enabled("strap_right",gear.slots.bag=="rack_vehicle")
	if gear.held!="":game.hand.visible=true
	if is_instance_valid(gear_glove):gear_glove.visible=gear.slots.glove_r=="worn"
	var basic:Node=game.hand.get_node_or_null("hand_right")
	if basic!=null:
		if cabin.right_hand_preview():basic.visible=gear.slots.glove_r!="worn"
		else:toggle_skin(basic,gear.slots.glove_r!="worn")
	if cabin.stage09_hand_preview and is_instance_valid(gear_glove):refresh_stage09_pose()
	elif cabin.stage06_hand_preview and is_instance_valid(gear_glove):pose_stage06_grip(gear_glove,game.state.held!="" or gear.held!="")
func refresh_stage09_pose()->void:
	if not cabin.stage09_hand_preview or not is_instance_valid(gear_glove):return
	var held:String=game.state.held
	var active_action:String=game.action_kind if game.tx.active_id!=0 else ""
	var target:String=game.tx.action.target if game.tx.active_id!=0 else ""
	var subject:=held if held!="" else gear.held
	if active_action in ["pick","gear_pick"]:subject=target
	var action:="MugGrip" if subject=="mug" else ("RadioGrip" if subject=="mic" or subject=="portable_radio" else "RescueGrip")
	if subject in ["spoon","paper"]:action="PinchGrip"
	elif subject in ["jug","bag","throw_kit","thermal","beacon","holder"]:action="CarryGrip"
	if active_action in ["toggle_entry","toggle_cabinet","toggle_lid","toggle_tap"] or active_action.begins_with("house_open_") or active_action.begins_with("house_close_") or game.drag_id!="":action="DoorGrip"
	elif active_action.begins_with("toggle_") or active_action.begins_with("house_heat_") or active_action=="house_weather" or active_action in ["brew","stop_brew","wake_alarm"]:action="ButtonPress"
	elif active_action=="gear_secure":action="PinchGrip"
	elif game.rescue!=null and game.rescue.active() and game.rescue.stage==game.rescue.PULL:action="RopeGrip"
	var closed:bool=subject!="" or active_action!="" or game.drag_id!="" or (game.rescue!=null and game.rescue.hand_wanted())
	# Keep exactly one transition writer on this rig. The hand remains closed
	# while the drawer/door travels, then uncurls during the release.
	if game.household_reach.active():
		action="PinchGrip" if game.household_reach.act=="house_eat" else "DoorGrip"
		closed=game.household_reach.release_time<=0.
	stage09_pose_key=action+str(closed)
	worn_pose.request(action,closed,.23 if closed else .25);bare_pose.request(action,closed,.23 if closed else .25)
	if is_instance_valid(game.left_hand):
		var use_left:bool=not riding and (subject=="bag" or active_action=="pour" or (game.rescue!=null and game.rescue.active() and game.rescue.stage==game.rescue.PULL))
		game.left_hand.visible=use_left
		if is_instance_valid(left_gear_glove):left_gear_glove.visible=gear.slots.glove_l=="worn"
		var left_bare:Node=game.left_hand.get_node_or_null("hand_left")
		if left_bare!=null:left_bare.visible=gear.slots.glove_l!="worn"
		left_worn_pose.request(action,closed,.24);left_bare_pose.request(action,closed,.24)
func pose_stage09_grip(model:Node,action:String,closed:bool)->void:
	var anim:=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if anim==null or not anim.has_animation(action):return
	anim.play(action)
	anim.seek(anim.get_animation(action).length*.485 if closed else 0.,true)
	anim.pause()
func pose_stage06_grip(model:Node,closed:bool)->void:
	var anim:=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if anim==null or not anim.has_animation("RescueGrip"):return
	# Imported Blender pose, no runtime cloth simulation or extra per-frame work.
	anim.play("RescueGrip")
	anim.seek(anim.get_animation("RescueGrip").length*.485 if closed else 0.,true)
	anim.pause()
func toggle_skin(n:Node,on:bool)->void:
	if n is MeshInstance3D and (str(n.name).begins_with("NathanRightHand") or str(n.name).begins_with("Palm") or str(n.name).begins_with("Thenar") or str(n.name).begins_with("Finger") or str(n.name).begins_with("Thumb") or str(n.name).begins_with("Wrist")):n.visible=on
	for c in n.get_children():toggle_skin(c,on)
func hint(id:String)->String:
	if riding:
		var sled:=cabin.sled
		var engine:=key_text("ignition" if manual_start and not realistic_mode() else "vehicle_engine");var forward:=key_text("forward");var back:=key_text("back");var exit:=key_text("place");var parking_key:=key_text("stand")
		var quick:=" · %s рация · %s камера"%[key_text("vehicle_radio"),key_text("ride_view")]
		if mount_remaining>0.:return "Посадка…"
		if exit_remaining>0.:return "Выход…"
		if stop_request!=0:return "Торможение… выход после остановки" if stop_request==2 else "Торможение… стояночный тормоз"
		if detailed_start():
			if not sled.tether:return ("%s — чека · %s — выход"%[key_text("interact"),exit])+quick
			if not sled.ignition:return ("%s — зажигание · %s — выход"%[engine,exit])+quick
			if not sled.engine_on:return (( "%s — стартер · %s — выход"%[key_text("primary"),exit]) if not start_hold else "Стартер…")+quick
			if sled.parking:return ("%s — снять тормоз · %s — выход"%[parking_key,exit])+quick
		elif not sled.engine_on:
			# R is the primary documented key. Retain the proven W/I shortcuts.
			return ("%s — запуск · %s или %s — быстрый запуск · %s — выход"%[engine,forward,key_text("ignition"),exit])+quick
		elif sled.parking:
			return ("%s — вперёд · %s — задний ход после повторного нажатия · %s — заглушить · %s — выход"%[forward,back,engine,exit])+quick
		var motion:="%s газ · %s тормоз"%[forward,back]
		if detailed_start():motion+=" · %s реверс"%key_text("reverse")
		elif back_reverse_active:motion="%s задний ход · %s тормоз"%[back,forward]
		return motion+" · %s/%s руль · %s стояночный · %s мотор · %s фары · %s камера · %s центр · %s рация · %s выход"%[key_text("left"),key_text("right"),parking_key,engine,key_text("lights"),key_text("ride_view"),key_text("recenter"),key_text("vehicle_radio"),exit]
	if gear.pending_secure!="":return "E   Закрепить · "+str(NAMES[gear.pending_secure])
	if gear.held in Gear.WEAR:return "ЛКМ   Надеть · "+str(NAMES[gear.held])
	if gear.held in Gear.PACK and id=="bag":return "F   Уложить в сумку" if gear.bag_open else "Откройте сумку"
	if gear.held=="bag" and id=="cargo_rack":return "F   Установить сумку на багажник"
	if gear.held!="" and id in ["gear_bench","counter","desk","sill"]:return "F   Вернуть предмет"
	if id in ["mount","mount_right"]:return "F   Сесть на NR-700" if ready_for_current_trip() else "NR-700 · подготовьте экипировку"
	if id=="gear_bench" and gear.held=="" and gear.remove_next()!="" and can_remove_freely():return "E   Снять · "+str(NAMES.get(gear.remove_next(),"экипировка"))
	if id in ["strap_left","strap_right"]:return "ЛКМ   Ослабить фиксатор" if (gear.strap_left if id=="strap_left" else gear.strap_right) else "ЛКМ   Затянуть фиксатор"
	if gear.slots.has(id) and gear.held=="":
		if id=="bag":return "E   Закрыть сумку" if gear.bag_open else ("E   Взять сумку · ЛКМ открыть" if gear.packed() else "E   Открыть сумку")
		return "E   Взять · "+str(NAMES.get(id,id))
	return ""
func objective()->String:
	if riding:
		return "NR-700  •  %d км/ч  •  %d / %d м  %s"%[roundi(cabin.sled.speed_ms*3.6),roundi(nav_progress),roundi(cabin.surface.length),"R" if cabin.sled.reverse else ""]
	if not game.state.support_requested:return ""
	if gear.returned:return "Пост № 7  •  Маршрут туда и обратно пройден (прототип)"
	if gear.arrived:return "Озеро Лун  •  Берег достигнут. Следующий этап: поиск Ли."
	if gear.ready_to_ride():return "Вызов принят  •  Сядьте на NR-700"
	return "Выезд  •  "+str(NAMES.get(gear.missing(),gear.missing()))
func mount()->void:
	if riding:return
	var previous:Transform3D=game.player.camera.global_transform
	var vehicle:=cabin.sled
	mount_stand=vehicle.to_local(game.player.global_position)
	mount_yaw=wrapf(game.player.rotation.y-vehicle.rotation.y,-PI,PI)
	mount_side=1. if mount_stand.x>=0. else -1.
	exit_remaining=0.;rider_motion.reset();manual_start=false;stop_request=0;start_hold=false;blocked_until_release=true;reset_direction_input();reverse_recent_mode=game.interaction_profile.vehicle_mode
	riding=true;game.player.active=false;game.player.look_enabled=false;game.player.collision_layer=0;game.player.collision_mask=0;game.player.velocity=Vector3.ZERO;game.player.camera.current=false;game.hand.hide()
	game.player.reset_view();var s:=cabin.sled;s.ride_camera.current=true
	third_person=true;view_remaining=0.;look_yaw=0.;look_pitch=CameraRig.THIRD_PITCH;s.camera_pivot.rotation.y=PI
	mount_start_fov=game.player.camera.fov;s.ride_camera.fov=mount_start_fov
	mount_origin=s.global_transform.affine_inverse()*previous;mount_remaining=MOUNT_SECONDS;s.ride_camera.global_transform=previous
	for h in ride_hands:h.visible=false
	cabin.sled.set_commands(0,0,0)
	game.message("Реалистичный режим управления." if realistic_mode() else "Обычный режим управления.")
func dismount()->bool:
	var s:=cabin.sled
	if mount_remaining>0. or exit_remaining>0.:return false
	if s.speed_ms>.45 or not s.parking or s.engine_on or s.ignition or s.tether:game.message("Остановитесь, поставьте тормоз, выключите зажигание и отсоедините чеку.");return false
	var right:=s.global_basis.x.normalized()
	var chosen:=false
	for side in [mount_side,-mount_side]:
		var pos:=s.global_position+right*float(side)*1.05
		var query:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*2,pos-Vector3.UP*5,1,[s.get_rid()])
		var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():continue
		pos=hit.position+Vector3.UP*.03
		if not game.player.can_fit(game.player.STAND_HEIGHT,pos):continue
		exit_position=pos;exit_side=float(side);chosen=true;break
	if not chosen:game.message("Недостаточно места для безопасного выхода.");return false
	exit_origin=s.global_transform.affine_inverse()*s.ride_camera.global_transform
	exit_fov=s.ride_camera.fov;exit_remaining=EXIT_SECONDS;view_remaining=0.
	s.set_commands(0.,1.,0.)
	return true

func complete_dismount()->void:
	var s:=cabin.sled
	var previous:=s.ride_camera.global_transform
	var pos:=exit_position
	riding=false;stop_request=0;manual_start=false;reset_direction_input();third_person=true;view_remaining=0.;s.ride_camera.current=false;game.player.camera.current=true;game.player.position=pos;game.player.rotation.y=s.rotation.y+PI;game.player.eye.position=Vector3(0,1.73,0);game.player.eye.rotation.x=0;game.player.collision_layer=4;game.player.collision_mask=1|8;game.player.active=true;game.player.look_enabled=true;game.player.reset_view();game.player.fov_current=s.ride_camera.fov;game.player.camera.fov=s.ride_camera.fov;game.player.begin_transition(previous,.65)
	for h in ride_hands:h.visible=false
	var progress:float=cabin.surface.nearest(s.global_position).progress
	if progress>=cabin.surface.length-85 and not gear.arrived and game.state.support_requested and gear.ready_to_ride():gear.arrived=true;gear.route_events.append("lake_parked");game.say("Мэй: Ты у старого спуска. Группа в пути.",6.0);game.call_deferred("request_autosave")
	if gear.arrived and progress<20 and not gear.returned and (game.legacy_route_test() or (game.rescue!=null and game.rescue.can_return())):gear.returned=true;gear.route_events.append("home_return");game.message("Возвращение к посту. Завершите дежурство в доме.");game.call_deferred("request_autosave")
	
func pause(on:bool)->void:
	if not riding:return
	var s:=cabin.sled;start_hold=false;start_elapsed=0;reverse_armed=false;reverse_forward_pending=false;s.set_commands(0,1,0);s.freeze=on;blocked_until_release=true
func easy_stopped()->bool:
	var s:=cabin.sled
	return s.speed_ms<.40 and Vector2(s.linear_velocity.x,s.linear_velocity.z).length()<.40 and absf(s.linear_velocity.y)<.8 and s.contacts>0
func easy_start(release_parking:bool=true)->bool:
	var s:=cabin.sled
	if stop_request!=0 or not easy_stopped():return false
	if not s.engine_on:
		reset_direction_input()
		s.set_commands(0.,1.,0.);s.parking=true;s.tether=true;s.set_ignition(true)
		if not s.start_engine():return false
	manual_start=false
	if release_parking:s.parking=false
	game.message("Двигатель запущен.")
	return true
func request_easy_stop(exit:bool)->void:
	start_hold=false;start_elapsed=0.;reset_direction_input()
	stop_request=2 if exit else 1
	cabin.sled.set_commands(0.,1.,0.)
	finish_easy_stop()
func finish_easy_stop()->void:
	if stop_request==0 or not easy_stopped():return
	var s:=cabin.sled;var leave:=stop_request==2
	stop_request=0;s.parking=true;s.set_ignition(false);s.tether=false;s.set_reverse(false)
	s.set_commands(0.,1.,0.);blocked_until_release=true;manual_start=false
	if leave:dismount()
	else:game.message("Двигатель выключен.")
func input(event:InputEvent)->bool:
	if not riding:return false
	if mount_remaining>0. or exit_remaining>0.:return true
	var s:=cabin.sled
	if event is InputEventMouseMotion:
		if game.paused:return true
		var yaw:float=look_yaw-event.screen_relative.x*game.player.sensitivity
		look_yaw=wrapf(yaw,-PI,PI) if third_person else clampf(yaw,-2.3,2.3)
		var pitch:float=look_pitch-event.screen_relative.y*game.player.sensitivity_y*(-1. if game.player.invert_y else 1.)
		look_pitch=clampf(pitch,-1.05,-.10) if third_person else clampf(pitch,-1.20,.65)
		return true
	if event.is_action_pressed("ride_view"):
		begin_view_switch(not third_person);return true
	if event.is_action_pressed("recenter"):
		if third_person:begin_view_switch(true)
		else:begin_view_switch(false)
		return true
	if event.is_action_pressed("vehicle_radio"):
		game.mounted_dispatch_radio()
		return true
	if event.is_action_pressed("interact"):
		if stop_request!=0:return true
		if s.speed_ms<.45 and not s.engine_on:s.tether=not s.tether;manual_start=s.tether
		else:game.message("Чеку можно отсоединить после остановки.")
		return true
	if event.is_action_pressed("vehicle_engine") or event.is_action_pressed("ignition"):
		if stop_request!=0:return true
		# R always performs the ordinary automatic sequence even if E accidentally
		# armed the old manual shortcut. I still operates as the detailed key.
		if realistic_mode() or (manual_start and event.is_action_pressed("ignition")):s.set_ignition(not s.ignition)
		elif s.engine_on:request_easy_stop(false)
		else:easy_start(event.is_action_pressed("ignition"))
		return true
	if event.is_action_pressed("forward"):
		# A fresh accelerator press, after sitting/releasing movement keys, is intentional.
		if not detailed_start() and not blocked_until_release and stop_request==0 and not Input.is_action_pressed("back"):
			if back_reverse_active and not easy_stopped():reverse_forward_pending=true;return true
			if back_reverse_active:
				s.set_reverse(false);reset_direction_input()
			reverse_armed=false
			if not s.engine_on or s.parking:easy_start()
		return true
	if event.is_action_pressed("back"):
		if not detailed_start() and not blocked_until_release and stop_request==0 and s.engine_on:
			# First S is always a brake. Only a new press after a measured stop selects
			# reverse; holding S while coming to a stop can never accelerate backwards.
			if easy_stopped() and reverse_armed and not Input.is_action_pressed("forward"):
				if s.set_reverse(true):
					back_reverse_active=true;reverse_forward_pending=false
					s.parking=false;game.message("Задний ход. Отпустите %s, чтобы остановиться; %s — вперёд после остановки."%[key_text("back"),key_text("forward")])
			else:reverse_armed=false
		return true
	if event.is_action_released("forward"):
		reverse_forward_pending=false
		return true
	if event.is_action_pressed("lights"):s.set_lamp(not s.headlamp_on);return true
	if event.is_action_pressed("stand"):
		if stop_request!=0:return true
		if s.speed_ms<.6:s.parking=not s.parking;reverse_armed=false;reverse_forward_pending=false
		else:game.message("Стояночный тормоз — только после остановки.")
		return true
	if event.is_action_pressed("reverse"):
		if stop_request!=0:return true
		if not s.set_reverse(not s.reverse):game.message("Реверс доступен после остановки.")
		else:reset_direction_input()
		return true
	if event.is_action_pressed("primary"):
		if stop_request!=0:return true
		if s.ignition and s.tether and s.parking and not s.engine_on:start_hold=true;start_elapsed=0.
		else:game.message("Перед запуском проверьте чеку, зажигание и тормоз.")
		return true
	if event.is_action_released("primary"):start_hold=false;start_elapsed=0;return true
	if event.is_action_pressed("place"):
		if realistic_mode():dismount()
		else:request_easy_stop(true)
		return true
	return true
func physics_tick(dt:float)->void:
	var s:=cabin.sled;var p:Vector3=s.global_position if riding else game.player.global_position;cabin.update_forest(p,dt)
	if not game.paused:
		worn_pose.tick(dt);bare_pose.tick(dt);left_worn_pose.tick(dt);left_bare_pose.tick(dt)
	if riding and is_instance_valid(game.left_hand):game.left_hand.visible=false
	if not riding:return
	game.player.position=s.position+Vector3(0,.20,0)
	if game.paused:return
	rider_motion.sample(s,dt,look_yaw)
	if exit_remaining>0.:
		exit_remaining=maxf(exit_remaining-dt,0.)
		var t:=1.-exit_remaining/EXIT_SECONDS
		var target:=Transform3D(Basis(Vector3.UP,s.rotation.y+PI),exit_position+Vector3.UP*1.73)
		var pose:=CameraRig.transition(s.global_transform*exit_origin,target,t,.44)
		pose.origin+=s.global_basis.x*exit_side*sin(t*PI)*.32
		s.ride_camera.global_transform=pose
		s.ride_camera.fov=lerpf(exit_fov,game.player.horizontal_fov,t*t*(3.-2.*t))
		if exit_remaining<=0.:complete_dismount()
		return
	if mount_remaining>0.:
		mount_remaining=maxf(mount_remaining-dt,0.)
		var a:=1.-mount_remaining/MOUNT_SECONDS
		var destination:=camera_target()
		var pose:=CameraRig.transition(s.global_transform*mount_origin,destination,a,.48)
		# The camera departs on the player's side, rather than passing through the head.
		pose.origin+=s.global_basis.x*mount_side*sin(a*PI)*.38
		pose.origin=clear_chase_transition(pose.origin)
		var rider_root:=RiderMotion.mount_root(a,mount_stand,mount_side,rider_motion.root_offset)
		var subject:=s.to_global(rider_root+Vector3.UP*1.10)
		var focus:=s.global_position+Vector3.UP*CameraRig.FOCUS_HEIGHT+s.global_basis.z.slide(Vector3.UP).normalized()*.18
		var aim:=subject.lerp(focus,RiderMotion.smooth_amount(a))
		var direction:=(aim-pose.origin).normalized()
		if a>.08 and direction.length_squared()>.5:
			var start_q:Quaternion=(s.global_transform*mount_origin).basis.orthonormalized().get_rotation_quaternion()
			var aim_q:=Basis.looking_at(direction,Vector3.UP).get_rotation_quaternion()
			pose.basis=Basis(start_q.slerp(aim_q,RiderMotion.segment(a,.08,.72)))
		s.ride_camera.global_transform=pose
		s.ride_camera.fov=lerpf(mount_start_fov,target_fov(),a*a*(3.-2.*a))
		if mount_remaining<=0.:blocked_until_release=Input.get_vector("left","right","forward","back").length_squared()>.001
		return
	update_ride_camera(dt)
	sync_vehicle_preferences()
	if start_hold:
		start_elapsed+=dt
		if start_elapsed>.7:s.start_engine();start_hold=false
	if stop_request!=0:
		s.set_commands(0.,1.,0.)
		finish_easy_stop()
	elif not qa_override:
		if blocked_until_release:
			if not (Input.is_action_pressed("forward") or Input.is_action_pressed("back") or Input.is_action_pressed("left") or Input.is_action_pressed("right")):blocked_until_release=false
			s.set_commands(0,1,0)
		else:
			var gas:=Input.is_action_pressed("forward");var brake:=Input.is_action_pressed("back")
			if back_reverse_active and not detailed_start():
				# S is the reverse accelerator only after deliberate selection. W or
				# releasing S applies the service brake. Never change gear in motion.
				if brake and not gas and not reverse_forward_pending and not s.parking:
					s.set_commands(1.,0.,-Input.get_axis("left","right"))
				else:
					s.set_commands(0.,1.,-Input.get_axis("left","right"))
					if easy_stopped():s.parking=true;reverse_armed=true
			else:
				# Service brake overrides accelerator. Easy mode holds a stopped sled on slopes.
				if not detailed_start() and brake and easy_stopped():s.parking=true;reverse_armed=true
				s.set_commands(float(gas and not brake),float(brake),-Input.get_axis("left","right"))
	cabin.tracks.emit_sled(s)
	grip_timer+=dt
	if grip_timer>.20:
		grip_timer=0.;s.surface_grip=cabin.surface.grip_at(s.global_position);nav_progress=cabin.surface.nearest(s.global_position).progress
		for cue in [[180.,"turn1","Мэй: У синей вехи держись дороги."],[470.,"turn2","Мэй: Озеро ниже по склону, у синих ориентиров."],[900.,"lowland","Мэй: Он слышит мотор. Чуть западнее красного ящика."]]:
			if game.state.support_requested and not gear.arrived and nav_progress>cue[0] and not cue[1] in gear.route_events:gear.route_events.append(cue[1]);game.say(cue[2])
	if s.global_position.y<-48:
		s.safe_stop();game.message("За пределами подготовленного маршрута. Загрузите последнее сохранение.")
func snapshot()->Dictionary:return {"gear":gear.snapshot(),"vehicle":cabin.sled.snapshot(),"tracks":cabin.tracks.snapshot(),"riding":riding}
func restore(data:Dictionary)->bool:
	if data.is_empty():
		# A v0.1 save predates departure state. Reset rather than inheriting items from another session.
		gear=Gear.new();cabin.tracks.restore([])
		cabin.sled.restore({"version":1,"position":[10.,cabin.surface.height_at(10,7)+.62,7.],"yaw":.54,"headlamp":false})
		riding=false;stop_request=0;manual_start=false;reset_direction_input();third_person=true;view_remaining=0.;exit_remaining=0.;cabin.sled.ride_camera.current=false;game.player.camera.current=true;game.player.collision_layer=4;game.player.collision_mask=1|8;game.player.look_enabled=true;refresh();return true
	var candidate:=Gear.new()
	if not data.get("gear") is Dictionary or not candidate.restore(data.gear):return false
	if not data.get("vehicle") is Dictionary or not (data.get("tracks") is Array or data.get("tracks") is Dictionary):return false
	if not cabin.sled.restore(data.vehicle) or not cabin.tracks.restore(data.tracks):return false
	gear=candidate;riding=false;stop_request=0;manual_start=false;reset_direction_input();third_person=true;view_remaining=0.;exit_remaining=0.;mount_remaining=0.;start_hold=false;qa_override=false;cabin.sled.ride_camera.current=false;game.player.camera.current=true;game.player.collision_layer=4;game.player.collision_mask=1|8
	if data.get("riding",false):
		var p:=cabin.sled.global_position+cabin.sled.global_basis.x*1.1;p.y=cabin.surface.height_at(p.x,p.z)+.05;game.player.position=p
	game.player.look_enabled=true;for h in ride_hands:h.visible=false
	refresh();return true


func rider_progress()->float:
	if exit_remaining>0.:return exit_remaining/EXIT_SECONDS
	if mount_remaining>0.:return 1.-mount_remaining/MOUNT_SECONDS
	return 1.

func animate_rider(body:NathanBodyVisual)->void:
	if not riding or body.skeleton==null:return
	var s:=cabin.sled
	var t:=rider_progress()
	var exiting:=exit_remaining>0.
	var origin:=s.to_local(exit_position) if exiting else mount_stand
	var yaw:=PI if exiting else mount_yaw
	var side:=exit_side if exiting else mount_side
	body.position=RiderMotion.mount_root(t,origin,side,rider_motion.root_offset)
	body.rotation.y=lerp_angle(yaw,PI,RiderMotion.segment(t,0.,.40))
	body.animate_rider_base(rider_motion,t,cabin.stage09_hand_preview)
	var heading:=s.global_basis*Basis(Vector3.UP,PI)
	for i in range(2):
		var leg_side:="R" if i==0 else "L"
		var ankle:=RiderMotion.mount_ankle(t,leg_side,origin,yaw,side)
		var feet_turn:=RiderMotion.segment(t,.12,.58)
		var foot_basis:=s.global_basis*Basis(Vector3.UP,lerp_angle(yaw,PI,feet_turn))
		body.foot_errors[i]=body.align_rider_leg(leg_side,s.to_global(ankle),foot_basis)
	var contacts:Array[bool]=[false,false]
	for i in range(ride_hands.size()):
		var h:=ride_hands[i]
		var arm_side:="R" if i==0 else "L"
		var wrist:=h.to_global(Vector3(0,.026,.072))
		if cabin.stage09_hand_preview and is_instance_valid(driver_rigs[i]):wrist=driver_rigs[i].to_global(driver_palms[i].origin)
		var near:bool=(arm_side=="L" and side>0.) or (arm_side=="R" and side<0.)
		var reach:=RiderMotion.segment(t,.15,.54) if near else RiderMotion.segment(t,.40,.92)
		var grip:=reach>.998 and (t>=.999 or body.arm_can_reach(arm_side,wrist))
		contacts[i]=grip
		h.visible=grip
		if not grip:
			var palm:Transform3D=body.skeleton.get_bone_global_pose(body.bones["hand_"+arm_side])
			var target:=body.skeleton.to_global(palm.origin).lerp(wrist,reach)
			driver_arm_error[i]=body.align_driver_arm(arm_side,target)
		elif cabin.stage09_hand_preview and is_instance_valid(driver_rigs[i]):
			var rig:=driver_rigs[i]
			var shoulder:=rig.to_local(body.driver_shoulder(arm_side))
			var pole:=shoulder+rig.global_basis.inverse()*(s.global_basis.x*(-.17 if i==0 else .17)-s.global_basis.y*.10+s.global_basis.z*.08)
			driver_arm_error[i]=DriverArmIK.solve(rig,rig.find_bone("UpperArm"),rig.find_bone("Forearm"),rig.find_bone("Palm"),shoulder,driver_palms[i].origin,pole,driver_palms[i].basis,driver_upper_refs[i],driver_lower_refs[i])
		else:driver_arm_error[i]=body.align_driver_arm(arm_side,wrist)
	body.set_rider_contacts(contacts[0],contacts[1])
	s.driver_lamp_anchor.global_transform=body.rider_lamp_transform()

static func ride_fov(walk_fov:float)->float:
	return clampf(walk_fov+28.,86.,120.)


func target_fov()->float:
	return CameraRig.third_fov(game.player.horizontal_fov) if third_person else minf(ride_fov(game.player.horizontal_fov)+(4. if game.body.reconstructed else 0.),124.)

func begin_view_switch(mode:bool)->void:
	var s:=cabin.sled
	view_origin=s.global_transform.affine_inverse()*s.ride_camera.global_transform
	view_start_fov=s.ride_camera.fov;view_remaining=VIEW_SECONDS
	third_person=mode;look_yaw=0.;look_pitch=CameraRig.THIRD_PITCH if third_person else (RIDE_CENTER_PITCH if game.body.reconstructed else -.56)

func camera_target()->Transform3D:
	var s:=cabin.sled
	# The rebuilt body/hood changes the rider silhouette. Place mounted first-person camera at the anatomical eyes, not a legacy chassis offset behind the hood.
	if not third_person and game.body.reconstructed and is_instance_valid(game.body.skeleton) and mount_remaining<=0. and exit_remaining<=0.:
		var body:NathanBodyVisual=game.body
		var rest:Transform3D=body.rest_global.head;var head:=body.skeleton.get_bone_global_pose(body.bones.head)
		var eye:=body.skeleton.to_global(head*(rest.affine_inverse()*Vector3(0,1.735,-.155)))
		s.camera_pivot.global_position=eye+s.global_basis.y*.15-s.global_basis.z*.19
	s.camera_pivot.rotation.y=PI+(0. if third_person else look_yaw)
	if third_person:return camera_rig.chase_target(s,look_yaw,look_pitch)
	return s.camera_pivot.global_transform*Transform3D(Basis(Vector3.RIGHT,look_pitch),Vector3.ZERO)

func update_ride_camera(dt:float)->void:
	var s:=cabin.sled
	var target:=camera_target()
	if view_remaining>0.:
		view_remaining=maxf(view_remaining-dt,0.)
		var t:=1.-view_remaining/VIEW_SECONDS
		var pose:=CameraRig.transition(s.global_transform*view_origin,target,t,.12)
		if third_person:pose.origin=clear_chase_transition(pose.origin)
		s.ride_camera.global_transform=pose
		s.ride_camera.fov=lerpf(view_start_fov,target_fov(),t*t*(3.-2.*t))
	elif third_person:
		var old:=s.ride_camera.global_transform
		var result:=old.interpolate_with(target,1.-exp(-12.*dt))
		# Never ease through a wall when the boom retracts.
		var forward:=s.global_basis.z.slide(Vector3.UP).normalized()
		var focus:=s.global_position+Vector3.UP*CameraRig.FOCUS_HEIGHT+forward*.18
		result.origin=camera_rig.clear_position(s,focus,result.origin)
		result.basis=Basis.looking_at((focus-result.origin).normalized(),Vector3.UP)
		s.ride_camera.global_transform=result
		s.ride_camera.fov=target_fov()
	else:
		s.ride_camera.global_transform=target
		s.ride_camera.fov=target_fov()


func clear_chase_transition(pos:Vector3)->Vector3:
	var s:=cabin.sled
	var forward:=s.global_basis.z.slide(Vector3.UP).normalized()
	var focus:=s.global_position+Vector3.UP*CameraRig.FOCUS_HEIGHT+forward*.18
	return camera_rig.clear_position(s,focus,pos)


func rider_head_clear(body:NathanBodyVisual)->bool:
	if not third_person and exit_remaining<=0. and view_remaining<=0.:return false
	if body.skeleton==null:return false
	var head:=body.skeleton.to_global(body.skeleton.get_bone_global_pose(body.bones.head).origin)
	# At the beginning and end of transitions the first-person eye is on the head.
	return cabin.sled.ride_camera.global_position.distance_to(head)>.38
