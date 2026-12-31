extends RefCounted
class_name OutpostLakeRescue
# The lake operation is an authored fictional gameplay sequence, not a real-world
# rescue tutorial. The player's camera, location and individual actions drive it.
const LOCATE:=0
const REPORT:=1
const FETCH_LINE:=2
const PREPARE:=3
const AIM:=4
const PULL:=5
const FETCH_WRAP:=6
const APPLY_WRAP:=7
const FETCH_BEACON:=8
const SET_BEACON:=9
const HANDOFF:=10
const REPACK:=11
const COMPLETE:=12
const PULL_STEPS:=8
const FLIGHT_LENGTH:=1.15
const RETRIEVAL_STEPS:=3
const STROKE_DURATION:=.30
const TeamScene = preload("res://missions/day_01/rescue_team_scene.gd")
const TEAM_DELAY:=TeamScene.ARRIVED
const LEGACY_TEAM_DELAY:=4.
var game:Node
var cabin:CabinWorld
var stage:=LOCATE
var pulls:=0
var attempts:=0
var missed:=0
var events:Array[String]=[]
var team_time:=0.
var transfer_time:=0.
var team_scene:TeamScene
var flight_time:=0.
var flight_from:=Vector3.ZERO
var flight_to:=Vector3.ZERO
var flight_hit:=false
# AIM has three physical states: in hand, in flight, or resting on the ice.
# Preserve the original stage numbers: old saves refer to them directly.
var retrieval_steps:=-1 # -1 = no loose line
var stroke_time:=0.
var bank:=Vector3.ZERO
var opening:=Vector3.ZERO
var shore:=Vector3.ZERO
var team_wait:=Vector3.ZERO
var scene:Node3D
# Permanent lake geometry, authored collision and rope remain mounted in
# LakeRescue. The crew/props live in a separate, releasable detail subtree.
var detail_root:Node3D
const DETAIL_RELEASE_DISTANCE:=200.0
const LeeCarver = preload("res://actors/lee_carver.gd")
var victim:LeeCarver
var responders:Array[NathanBodyVisual]=[]
var water_mesh:MeshInstance3D
var rope_mesh:MeshInstance3D
var rope_buffer:=ImmediateMesh.new()
var last_rope_a:=Vector3.ZERO
var last_rope_b:=Vector3.ZERO
var last_rope_sag:=-1.
var last_rope_grounded:=false
var rope_material:StandardMaterial3D
var flight_bag:Node3D
var hand_asset:Node3D
var hand_name:=""
var wrapped:MeshInstance3D
var beacon:Node3D
var beacon_light:OmniLight3D
var plan_mesh:Node3D
var scene_loaded:=false
var tick_time:=0.
var last_active_state:=false

func setup(g:Node)->void:
	game=g;cabin=g.cabin
	var end:Vector3=cabin.surface.position_at(cabin.surface.length)
	bank=Vector3(end.x-4,cabin.surface.height_at(end.x-4,839)+.05,839.)
	shore=Vector3(end.x-5,cabin.surface.height_at(end.x-5,841)+.05,841.)
	opening=Vector3(end.x-5,-36.865,854.)
	team_wait=Vector3(end.x-9,cabin.surface.height_at(end.x-9,837)+.05,837.)
	scene=Node3D.new();scene.name="LakeRescue";cabin.add_child(scene)
	build_water()
	# Block direct entry to the authored water opening. The underlying broad
	# terrain mesh has no cutout and is intentionally not traversable here.
	var guard:=StaticBody3D.new();guard.name="ThinIceGameplayBoundary";guard.collision_layer=1;guard.collision_mask=4
	scene.add_child(guard);guard.position=opening+Vector3.UP*.1
	var c:=CollisionShape3D.new();var sh:=CylinderShape3D.new();sh.radius=2.2;sh.height=4.0;c.shape=sh;guard.add_child(c)
	rope_material=StandardMaterial3D.new();rope_material.albedo_color=Color(.92,.24,.055);rope_material.roughness=.85;rope_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	rope_mesh=MeshInstance3D.new();rope_mesh.name="RescueLine";rope_mesh.mesh=rope_buffer;rope_mesh.material_override=rope_material;rope_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scene.add_child(rope_mesh)

func build_water()->void:
	# The local aperture affects visible ice only; gameplay boundary stays authored.
	water_mesh=preload("res://world/lake_opening_visual.gd").build(scene,opening)

func ensure_scene()->void:
	if scene_loaded:return
	scene_loaded=true
	detail_root=Node3D.new();detail_root.name="RescueDetail";scene.add_child(detail_root)
	plan_mesh=cabin.asset("blue_marker",bank,detail_root);plan_mesh.name="RescueWorkArea";cabin.target("rescue_bank",bank+Vector3.UP*.65,.52,detail_root)
	victim=LeeCarver.new();detail_root.add_child(victim)
	victim.name="Li";victim.position=opening-Vector3.UP*1.19
	victim.look_at(bank+Vector3.UP*victim.position.y-Vector3.UP*bank.y,Vector3.UP)
	flight_bag=cabin.asset("gear_throw",opening,detail_root);flight_bag.name="AnimatedLineBag";flight_bag.visible=false
	beacon=cabin.asset("gear_beacon",bank+Vector3(.8,0,.7),detail_root);beacon.name="ActiveEmergencyBeacon";beacon.visible=false
	beacon_light=OmniLight3D.new();beacon_light.light_color=Color(1.,.34,.08);beacon_light.omni_range=3.0;beacon_light.light_energy=.75;beacon_light.position=Vector3(0,.15,0);beacon_light.shadow_enabled=false;beacon.add_child(beacon_light)
	cabin.target("rescue_victim",opening+Vector3.UP*.25,.52,detail_root)
	cabin.target("rescue_team",team_wait+Vector3.UP*.9,.52,detail_root)
	cabin.target("rescue_beacon",bank+Vector3(.8,.13,.7),.22,detail_root)
	wrapped=build_cover();detail_root.add_child(wrapped);wrapped.visible=false
	refresh()

# An evacuated crew is not part of the distant cabin's working set. Retire
# only after the actual evacuation timeline finishes, the player is well
# beyond the lake's prefetch/visibility thresholds AND the convoy terminal.
# This keeps the complete observable episode, even if the player follows it.
# Quest clocks/events, save schema, water and permanent boundary are untouched.
func retire_detail_if_distant()->bool:
	if not scene_loaded or stage!=COMPLETE or transfer_time<TeamScene.GONE:return false
	var p:Vector3=game.player.global_position
	if Vector2(p.x-opening.x,p.z-opening.z).length_squared()<=DETAIL_RELEASE_DISTANCE*DETAIL_RELEASE_DISTANCE:return false
	if team_scene!=null and p.distance_squared_to(team_scene.exit_point)<135.*135.:return false
	stop_audio()
	for id in ["rescue_bank","rescue_victim","rescue_team","rescue_beacon"]:
		cabin.set_target_enabled(id,false);cabin.targets.erase(id)
	# Queued deletion avoids freeing physics objects while stepping physics.
	scene.visible=false;detail_root.queue_free();detail_root=null
	scene_loaded=false
	team_scene=null;responders.clear()
	victim=null;flight_bag=null;beacon=null;beacon_light=null;wrapped=null;plan_mesh=null
	rope_buffer.clear_surfaces()
	return true

func make_responder()->NathanBodyVisual:
	var body:=NathanBodyVisual.new();body.reconstructed=false;detail_root.add_child(body)
	var slots:Dictionary={}
	for key in ["parka","trousers","boot_l","boot_r","glove_l","glove_r"]:slots[key]="worn"
	slots["portable_radio"]="worn"
	body.update_outfit(slots);body.display_body=true;body.visible=true
	for mesh in body.groups:
		var n:=String(mesh.name)
		if n.begins_with("ShadowHead"):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if n.begins_with("Winter") and (n.contains("Torso") or n.contains("Arm")):
			for i in range(mesh.mesh.get_surface_count()):
				var base:=mesh.get_active_material(i) as StandardMaterial3D
				if base==null:continue
				# Shared mesh and textures retained; instance-only material variant.
				var variant:=base.duplicate() as StandardMaterial3D;variant.albedo_color=Color(.90,.93,.58)
				mesh.set_surface_override_material(i,variant)
	return body

func build_cover()->MeshInstance3D:
	# Curved reflective blanket over a prone character. Wrinkle rows, not cube.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertices:Array[Vector3]=[]
	for i in range(13):
		var z:=lerpf(-.82,.82,float(i)/12)
		for j in range(9):
			var x:=lerpf(-.43,.43,float(j)/8)
			var y:=.075+.22*maxf(0.,1.-pow(absf(x)/.43,1.8))*(.82+.18*cos(z*3.4))+.012*sin(22.*z+float(j))+.009*cos(30.*x+7.*z)
			vertices.append(Vector3(x,y,z))
	for i in range(12):
		for j in range(8):
			var k:=i*9+j
			for idx in [k,k+9,k+1,k+1,k+9,k+10]:st.set_uv(Vector2(float(idx%9)/8,float(idx/9)/12));st.add_vertex(vertices[idx])
	st.generate_normals();var mesh:=MeshInstance3D.new();mesh.name="UnfoldedThermalCover";mesh.mesh=st.commit()
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.68,.56,.27);mat.metallic=.66;mat.roughness=.37;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mesh.material_override=mat
	return mesh

func hand_wanted()->bool:
	return active() and ((stage in [PREPARE,AIM] and flight_time<=0.) or stage in [PULL,APPLY_WRAP,SET_BEACON])
func active()->bool:
	return game!=null and game.departure!=null and game.departure.gear.arrived and not game.departure.gear.returned and not game.departure.riding
func near(p:Vector3,r:float)->bool:
	var v:Vector3=game.player.global_position-p
	return Vector2(v.x,v.z).length()<=r and absf(v.y)<4.
func has_view(p:Vector3,angle:float)->bool:
	var cam:Camera3D=game.player.camera
	var v:=p-cam.global_position
	return v.length()>.1 and (-cam.global_basis.z).dot(v.normalized())>=cos(deg_to_rad(angle))
func beside_bag(id:String)->bool:
	return near(cabin.sled.global_position,3.8) and (id in ["bag","cargo_rack","strap_left","strap_right"] or has_view(cabin.sled.global_position+Vector3(0,.35,-.65),28.))
func at_work(id:String)->bool:
	return near(bank,3.4) and (id=="rescue_bank" or has_view(opening,38.) or has_view(bank+Vector3.UP*.65,32.))
func target_position()->Vector3:
	if stage>=FETCH_WRAP:return shore+Vector3.UP*.45
	return opening.lerp(shore,float(pulls)/float(PULL_STEPS))+Vector3.UP*.38

func resolve(kind:String,id:String)->String:
	if not active():return ""
	if game.state.held!="" or game.departure.gear.held!="":return ""
	if flight_time>0. and kind=="primary":return "!Комплект в полёте."
	match stage:
		LOCATE:
			if kind=="interact" and near(opening,25.) and has_view(target_position(),12.):return "rescue_locate"
		REPORT:
			if kind=="radio" and near(opening,45.):return "rescue_report" if game.departure.gear.slots.portable_radio=="worn" else "!Нужна нагрудная рация."
		FETCH_LINE:
			if kind=="interact" and beside_bag(id):return "rescue_fetch_line"
		PREPARE:
			if kind=="interact" and at_work(id):return "rescue_prepare"
		AIM:
			if kind=="primary" and near(bank,3.4):
				if retrieval_steps>=0:
					return "rescue_retrieve" if stroke_time<=0. else "!Линия движется."
				return "rescue_throw"
			if kind=="primary" and id.begins_with("rescue_"):return "!Вернитесь к обозначенной игровой позиции."
		PULL:
			if kind=="primary" and near(bank,3.4):return "rescue_pull"
			if kind=="primary" and id.begins_with("rescue_"):return "!Вернитесь к игровой позиции."
		FETCH_WRAP:
			if kind=="interact" and beside_bag(id):return "rescue_fetch_wrap"
		APPLY_WRAP:
			if kind=="interact" and near(shore,2.4) and (id=="rescue_victim" or has_view(target_position(),45.)):return "rescue_wrap"
		FETCH_BEACON:
			if kind=="interact" and beside_bag(id):return "rescue_fetch_beacon"
		SET_BEACON:
			if kind in ["interact","place"] and near(bank,3.4) and (id.begins_with("rescue_") or has_view(bank+Vector3.UP*.65,40.)):return "rescue_beacon"
		HANDOFF:
			if kind=="interact" and near(team_wait,2.7) and team_time>=TEAM_DELAY and (id=="rescue_team" or has_view(team_wait+Vector3.UP*.9,42.)):return "rescue_handoff"
		REPACK:
			if kind=="interact" and beside_bag(id):return "rescue_repack"
	return ""

func commit(action:String,id:String)->void:
	# All gates are checked again at contact; no remote/cancelled interactions.
	var kind:="interact"
	if action=="rescue_report":kind="radio"
	elif action in ["rescue_throw","rescue_pull","rescue_retrieve"]:kind="primary"
	if resolve(kind,id)!=action:return
	match action:
		"rescue_locate":
			stage=REPORT;events.append("victim_located");game.say("Ли: Здесь! Я слышу вас!");checkpoint()
		"rescue_report":
			stage=FETCH_LINE;events.append("dispatcher_reported");game.say("Натан: Вижу Ли. Начинаю работу.\nМэй: Принято, остаёмся на связи.");checkpoint()
		"rescue_fetch_line":
			if game.departure.gear.slots.throw_kit!="bag":game.message("Комплект остался на посту.");return
			stage=PREPARE;events.append("line_retrieved")
		"rescue_prepare":
			stage=AIM;events.append("line_prepared");game.message("Комплект готов. Прицельтесь в отмеченного персонажа.");checkpoint()
		"rescue_throw":
			attempts+=1;flight_hit=has_view(target_position(),6.2)
			flight_time=FLIGHT_LENGTH;flight_from=game.drag_grasp_world()
			flight_to=target_position() if flight_hit else miss_landing()
			events.append("throw_attempt")
		"rescue_retrieve":
			retrieval_steps+=1;stroke_time=STROKE_DURATION
			game.message("Линия: %d из %d"%[retrieval_steps,RETRIEVAL_STEPS])
			checkpoint()
		"rescue_pull":
			pulls=mini(PULL_STEPS,pulls+1);game.message("Подтягивание: %d%%"%int(float(pulls)/float(PULL_STEPS)*100.))
			if pulls>=PULL_STEPS:
				stage=FETCH_WRAP;events.append("victim_on_shore");game.say("Мэй: Вижу отметку. Группа подходит.");checkpoint()
		"rescue_fetch_wrap":
			if game.departure.gear.slots.thermal!="bag":game.message("Теплопакет не найден.");return
			stage=APPLY_WRAP;events.append("thermal_retrieved")
		"rescue_wrap":
			stage=FETCH_BEACON;events.append("victim_wrapped");game.say("Ли: Спасибо…");checkpoint()
		"rescue_fetch_beacon":
			if game.departure.gear.slots.beacon!="bag":game.message("Маяк не найден.");return
			stage=SET_BEACON;events.append("beacon_retrieved")
		"rescue_beacon":
			stage=HANDOFF;team_time=0.;transfer_time=0.;events.append("beacon_set");game.say("Мэй: Маяк принят. Группа на подходе.");checkpoint()
		"rescue_handoff":
			stage=REPACK;transfer_time=0.;events.append("victim_handed_off");game.say("Группа: Мы забираем Ли. Натан, возвращайтесь на пост.");checkpoint()
		"rescue_repack":
			stage=COMPLETE;events.append("equipment_collected");game.message("Операция завершена. Возвращайтесь домой.");checkpoint()
	refresh()
func stop_audio()->void:
	# Window close can happen while the independent convoy is driving. Release
	# its playback before SceneTree shutdown, like the player's engine stream.
	if team_scene==null or not is_instance_valid(team_scene.vehicle):return
	var engine:AudioStreamPlayer3D=team_scene.vehicle.engine_audio
	if is_instance_valid(engine):engine.stop();engine.stream=null
func checkpoint()->void:
	game.call_deferred("request_autosave")
func blocks_departure()->bool:
	return game!=null and game.departure.gear.arrived and not game.departure.gear.returned and stage>LOCATE and stage<COMPLETE
func can_return()->bool:return stage==COMPLETE
func hint(id:String)->String:
	if not active():return ""
	if flight_time>0.:return "Комплект в полёте…"
	match stage:
		LOCATE:
			if near(opening,25.) and has_view(target_position(),12.):return "E   Окликнуть пострадавшего"
		REPORT:
			if near(opening,45.):return "R   Сообщить диспетчеру"
		FETCH_LINE,FETCH_WRAP,FETCH_BEACON,REPACK:
			if beside_bag(id):return {"2":"E   Достать бросательный комплект","6":"E   Достать теплопакет","8":"E   Достать маяк","11":"E   Собрать спасательное снаряжение"}.get(str(stage),"")
		PREPARE:
			if at_work(id):return "E   Подготовить комплект"
		AIM:
			if near(bank,3.4) and retrieval_steps>=0:return "ЛКМ   Выбрать линию (%d/%d)"%[retrieval_steps,RETRIEVAL_STEPS]
			if near(bank,3.4):return "ЛКМ   Бросить" if has_view(target_position(),6.2) else "Наведите прицел на Ли · ЛКМ бросить"
		PULL:
			if near(bank,3.4):return "ЛКМ   Подтягивать (%d/%d)"%[pulls,PULL_STEPS]
		APPLY_WRAP:
			if near(shore,2.4):return "E   Укрыть Ли"
		SET_BEACON:
			if near(bank,3.4):return "E / F   Активировать маяк"
		HANDOFF:
			if team_time<TeamScene.DRIVE:return "Фары на дороге • группа приближается"
			if team_time<TEAM_DELAY:return "Группа выходит к берегу…"
			if near(team_wait,2.7):return "E   Передать Ли прибывшей группе"
	return ""
func objective()->String:
	if not active():return ""
	match stage:
		LOCATE:return "Озеро Лун • Найдите Ли у полыньи за синей вехой"
		REPORT:return "Озеро Лун • Свяжитесь с диспетчером (R)"
		FETCH_LINE:return "Озеро Лун • Достаньте спасательный комплект из сумки на снегоходе"
		PREPARE:return "Озеро Лун • Подготовьте комплект у синей метки"
		AIM:
			if flight_time>0.:return "Озеро Лун • Комплект в полёте"
			if retrieval_steps>=0:return "Озеро Лун • Верните комплект к берегу (%d/%d)"%[retrieval_steps,RETRIEVAL_STEPS]
			return "Озеро Лун • Прицельтесь и бросьте комплект"
		PULL:return "Озеро Лун • Подтягивание %d%%"%int(float(pulls)/PULL_STEPS*100.)
		FETCH_WRAP:return "Озеро Лун • Возьмите теплопакет из сумки"
		APPLY_WRAP:return "Озеро Лун • Подойдите к Ли и укройте его"
		FETCH_BEACON:return "Озеро Лун • Возьмите маяк из сумки"
		SET_BEACON:return "Озеро Лун • Установите маяк у рабочей метки"
		HANDOFF:return "Озеро Лун • Дождитесь группы на берегу" if team_time<TEAM_DELAY else "Озеро Лун • Передайте пострадавшего прибывшей группе"
		REPACK:return "Озеро Лун • Соберите снаряжение у снегохода"
		COMPLETE:return "Озеро Лун • Возвращайтесь на пост"
	return ""

func set_hand_asset(name:String)->void:
	if name==hand_name and (name=="" or is_instance_valid(hand_asset)):return
	if is_instance_valid(hand_asset):hand_asset.queue_free();hand_asset=null
	hand_name=name
	if name!="":
		hand_asset=cabin.asset(name,Vector3(-.06,-.10,-.04),game.hold);hand_asset.name="RescueHeldProp"
func spawn_team()->void:
	if team_scene!=null:return
	for i in 2:
		var b:=make_responder();b.name="Responder"+str(i+1);responders.append(b)
	team_scene=TeamScene.new();team_scene.setup(detail_root,cabin.surface,team_wait,shore,responders,victim,wrapped,cabin.sled.global_position)
func refresh()->void:
	if game==null:return
	if game.departure.gear.arrived and near(opening,115.) and not scene_loaded:ensure_scene()
	var carried:=""
	if active():
		if stage in [PREPARE,AIM] and flight_time<=0. and retrieval_steps<0:carried="gear_throw"
		elif stage==APPLY_WRAP:carried="gear_blanket"
		elif stage==SET_BEACON:carried="gear_beacon"
	set_hand_asset(carried)
	if carried!="" or (active() and (stage==PULL or retrieval_steps>=0)):game.hand.visible=true
	if game.departure!=null and cabin.stage09_hand_preview:game.departure.refresh_stage09_pose()
	if not scene_loaded:return
	sync_loose_kit()
	victim.visible=stage<=HANDOFF
	cabin.set_target_enabled("rescue_bank",active() and stage in [PREPARE,SET_BEACON])
	cabin.set_target_enabled("rescue_victim",active() and stage in [LOCATE,APPLY_WRAP])
	cabin.set_target_enabled("rescue_team",active() and stage==HANDOFF and team_time>=TEAM_DELAY)
	cabin.set_target_enabled("rescue_beacon",active() and stage==SET_BEACON)
	beacon.visible=stage>=HANDOFF and stage<COMPLETE
	wrapped.visible=stage>=FETCH_BEACON and stage<=HANDOFF
	if wrapped.visible:wrapped.position=shore+Vector3.UP*.24
	if team_scene!=null and stage<HANDOFF:
		team_scene.hide_convoy()
		for r in responders:r.hide()
	if stage<FETCH_WRAP:
		victim.rotation=Vector3.ZERO;victim.rotation.y=atan2(opening.x-bank.x,opening.z-bank.z)
	if stage>=FETCH_WRAP:
		victim.transform=Transform3D(TeamScene.prone_basis(),shore+Vector3(0,.25,.72))
		victim.rot("upper_L",.08);victim.rot("upper_R",.08);victim.rot("lower_L",-.10);victim.rot("lower_R",-.10)

	if stage>=HANDOFF:
		# A historical completed game need not allocate the team at all.
		if stage>HANDOFF and transfer_time>=TeamScene.GONE and team_scene==null:return
		spawn_team();team_scene.apply(team_time,-1. if stage==HANDOFF else transfer_time,0.)

func tick_team_clock(dt:float)->void:
	if team_scene!=null and ((stage==HANDOFF and team_time<TeamScene.DRIVE) or (stage>HANDOFF and transfer_time>=TeamScene.LEAVE and transfer_time<TeamScene.GONE)):
		if team_scene.waiting_for_player(game.player.global_position):return
	if stage==HANDOFF:
		var was:=team_time;team_time=minf(TEAM_DELAY,team_time+dt)
		if was<TEAM_DELAY and team_time>=TEAM_DELAY:
			events.append("team_arrived");game.message("Спасательная группа прибыла.");refresh();checkpoint()
	elif stage>HANDOFF and transfer_time<TeamScene.GONE:
		var was:=transfer_time;var end:=TeamScene.GONE
		# Following the evacuation is allowed. At the distant lay-by keep the
		# same people/patient in view until the player has actually left them;
		# the near-end clock also persists in existing v3 save data.
		if team_scene!=null and was>=TeamScene.GONE-1.0 and game.player.global_position.distance_squared_to(team_scene.exit_point)<120.*120.:
			end=TeamScene.GONE-.001
		transfer_time=minf(end,transfer_time+dt)
		if was<TeamScene.LOADED and transfer_time>=TeamScene.LOADED:events.append("team_loaded_lee");checkpoint()
		if was<TeamScene.GONE and transfer_time>=TeamScene.GONE:events.append("team_left_lake");checkpoint()

func tick(dt:float)->void:
	if game==null or game.paused:return
	if not scene_loaded and (near(opening,105.) or (stage>HANDOFF and transfer_time<TeamScene.GONE)):ensure_scene()
	tick_team_clock(dt)
	if not scene_loaded or retire_detail_if_distant():return
	var is_active:=active()
	if is_active!=last_active_state:
		last_active_state=is_active;refresh()
	var escort:=team_scene!=null and stage>=HANDOFF
	if escort:team_scene.apply(team_time,-1. if stage==HANDOFF else transfer_time,dt)
	var observe_convoy:bool=escort and team_scene.vehicle.visible and game.player.global_position.distance_squared_to(team_scene.vehicle.global_position)<135.*135.
	if not (near(opening,135.) or observe_convoy):
		scene.visible=false;return
	scene.visible=true
	tick_time+=dt
	if victim.visible:victim.react(dt,game.player.camera.global_position,stage>=FETCH_WRAP,stage in [REPORT,FETCH_BEACON],stage)
	if flight_time>0.:
		flight_time=maxf(0.,flight_time-dt)
		if flight_time<=0.:
			preload("res://world/lake_opening_visual.gd").impact(water_mesh,flight_to)
			if flight_hit:
				stage=PULL;events.append("line_caught");game.say("Ли: Держу!")
			else:
				missed+=1;retrieval_steps=0;stroke_time=0.
				events.append("throw_missed");game.message("Мимо. Верните комплект к берегу.")
			checkpoint();refresh()
		else:sync_loose_kit()
	elif retrieval_steps>=0:
		stroke_time=maxf(0.,stroke_time-dt)
		if retrieval_steps==RETRIEVAL_STEPS and stroke_time<=0.:
			retrieval_steps=-1;stage=PREPARE;events.append("miss_recovered")
			game.message("Комплект у берега. Подготовьте его к новому броску.")
			checkpoint();refresh()
		else:sync_loose_kit()
		victim.position=opening-Vector3.UP*(1.19+.022*sin(tick_time*2.))
	elif stage==PULL:
		var to:=opening.lerp(shore,float(pulls)/float(PULL_STEPS))
		var goal:=to-Vector3.UP*lerpf(1.19,1.05,float(pulls)/PULL_STEPS)
		victim.position=victim.position.lerp(goal,minf(1.,dt*2.7));victim.rot("upper_L",-.72+.08*sin(tick_time*2.4));victim.rot("upper_R",-.72-.08*sin(tick_time*2.4))
		draw_line(game.drag_grasp_world(),victim.position+Vector3.UP*1.3,.10)
	else:
		if rope_buffer.get_surface_count()>0:rope_buffer.clear_surfaces()
		if stage<FETCH_WRAP:
			victim.position=opening-Vector3.UP*(1.19+.022*sin(tick_time*2.));victim.rot("upper_L",-.72+.09*sin(tick_time*2.));victim.rot("upper_R",-.72-.07*sin(tick_time*2.))
	if is_instance_valid(victim):preload("res://world/lake_opening_visual.gd").swimmer(water_mesh,victim.global_position,1.0 if stage<=PULL else 0.0)
	if escort:
		if beacon.visible:beacon_light.light_energy=.35+.55*maxf(0.,sin(tick_time*4.))
# Misses follow the camera bearing, land outside the opening and stay where
# they landed. A near miss clears the edge instead of visually hitting Li.
func miss_landing()->Vector3:
	var gaze:Vector3=-game.player.camera.global_basis.z
	var bearing:=Vector3(gaze.x,0.,gaze.z).normalized()
	if bearing.length_squared()<.01:bearing=(opening-bank).slide(Vector3.UP).normalized()
	var reach:=clampf(15.0+gaze.y*10.0,5.0,19.0)
	var pos:=flight_from+bearing*reach
	var away:=(pos-opening).slide(Vector3.UP)
	if away.length()<2.45:
		if away.length_squared()<.01:away=bearing.cross(Vector3.UP)
		pos=opening+away.normalized()*2.45
	pos.y=cabin.surface.height_at(pos.x,pos.z)+.09
	return pos

# The loose kit has one world mesh and one small rope mesh, including across saves.
# Reeling moves only the segment authorised by the most recent input.
func sync_loose_kit()->void:
	if not is_instance_valid(flight_bag):return
	var airborne:=flight_time>0.
	flight_bag.visible=airborne or retrieval_steps>=0
	if not flight_bag.visible:
		if stage!=PULL and rope_buffer.get_surface_count()>0:rope_buffer.clear_surfaces()
		return
	var anchor:Vector3=game.drag_grasp_world() if near(bank,3.4) else flight_from
	if airborne:
		var t:=1.-flight_time/FLIGHT_LENGTH
		flight_bag.position=flight_from.lerp(flight_to,t)+Vector3.UP*(sin(PI*t)*2.1)
		flight_bag.rotation.x=t*TAU
		draw_line(anchor,flight_bag.position,.055)
	else:
		var t:=clampf((float(retrieval_steps)-stroke_time/STROKE_DURATION)/float(RETRIEVAL_STEPS),0.,1.)
		var p:=flight_to.lerp(flight_from,t)
		var y:=cabin.surface.height_at(p.x,p.z)+.09
		p.y=lerpf(y,flight_from.y,smoothstep(.83,1.,t))
		flight_bag.position=p;flight_bag.rotation.x=-.14*t
		draw_line(anchor,p,.20,true)

func draw_line(a:Vector3,b:Vector3,sag:float,grounded:bool=false)->void:
	# A ribbon flips edge-on and vanishes at the very moment the player reels
	# it in. Five radial faces stay legible from either side (120 triangles).
	if rope_buffer.get_surface_count()>0 and last_rope_grounded==grounded and last_rope_sag==sag and last_rope_a.distance_squared_to(a)<.000004 and last_rope_b.distance_squared_to(b)<.000004:return
	last_rope_a=a;last_rope_b=b;last_rope_sag=sag;last_rope_grounded=grounded
	rope_buffer.clear_surfaces()
	if a.distance_squared_to(b)<.000004:return
	rope_buffer.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis:=(b-a).normalized()
	var side:=axis.cross(Vector3.UP).normalized() if absf(axis.y)<.98 else axis.cross(Vector3.RIGHT).normalized()
	var up:=side.cross(axis).normalized()
	var normals:=PackedVector3Array()
	for k in range(5):normals.append(side*cos(TAU*k/5.)+up*sin(TAU*k/5.))
	var previous:=a
	for i in range(1,13):
		var t:=float(i)/12.;var point:=a.lerp(b,t)-Vector3.UP*(sin(PI*t)*sag)
		if grounded:point.y=maxf(point.y,cabin.surface.height_at(point.x,point.z)+.032)
		for k in range(5):
			var n:=normals[k];var m:=normals[(k+1)%5];var u:=n*.009;var v:=m*.009
			rope_buffer.surface_set_normal(n);rope_buffer.surface_add_vertex(previous+u)
			rope_buffer.surface_set_normal(m);rope_buffer.surface_add_vertex(previous+v)
			rope_buffer.surface_set_normal(n);rope_buffer.surface_add_vertex(point+u)
			rope_buffer.surface_set_normal(m);rope_buffer.surface_add_vertex(previous+v)
			rope_buffer.surface_set_normal(m);rope_buffer.surface_add_vertex(point+v)
			rope_buffer.surface_set_normal(n);rope_buffer.surface_add_vertex(point+u)
		previous=point
	rope_buffer.surface_end()

func snapshot()->Dictionary:
	return {"version":3,"transfer_time":transfer_time,"stage":stage,"pulls":pulls,"attempts":attempts,"missed":missed,"team_time":team_time,"events":events.duplicate(),
		"line":{"remaining":flight_time,"from":[flight_from.x,flight_from.y,flight_from.z],"to":[flight_to.x,flight_to.y,flight_to.z],
		"hit":flight_hit,"retrieval":retrieval_steps,"stroke":stroke_time}}

static func number(v:Variant)->bool:
	return (v is int or v is float) and is_finite(float(v))
static func whole(v:Variant)->bool:
	return number(v) and float(v)==floorf(float(v))
static func saved_point(v:Variant)->bool:
	if not v is Array or v.size()!=3:return false
	for x in v:if not number(x) or absf(float(x))>1500.:return false
	return true

func restore(d:Dictionary)->bool:
	# Validate everything before changing the current scene. Version 1 had no
	# in-flight state; its AIM checkpoint intentionally restores a prepared kit.
	if d.is_empty():d={"version":1,"stage":LOCATE,"pulls":0,"attempts":0,"missed":0,"team_time":0.,"events":[]}
	if not whole(d.get("version")) or int(d.version) not in [1,2,3] or not d.get("events") is Array:return false
	for k in ["stage","pulls","attempts","missed"]:if not whole(d.get(k)):return false
	if not number(d.get("team_time")):return false
	var ss:=int(d.stage);var pp:=int(d.pulls);var aa:=int(d.attempts);var mm:=int(d.missed);var tt:=float(d.team_time)
	if ss<LOCATE or ss>COMPLETE or pp<0 or pp>PULL_STEPS or aa<0 or mm<0 or mm>aa or tt<0. or tt>(TEAM_DELAY if int(d.version)==3 else LEGACY_TEAM_DELAY):return false
	if ss>=FETCH_WRAP and pp!=PULL_STEPS:return false
	for event in d.events:if not event is String:return false
	var left:=0.;var stroke:=0.;var reels:=-1;var hit:=false;var start:=Vector3.ZERO;var end:=Vector3.ZERO
	var handoff:=0.
	if int(d.version)==3:
		if not number(d.get("transfer_time")):return false
		handoff=float(d.transfer_time)
		if handoff<0. or handoff>TeamScene.GONE or (ss<=HANDOFF and handoff!=0.) or (ss<HANDOFF and tt!=0.) or (ss>HANDOFF and tt!=TEAM_DELAY):return false
	else:
		# Older arrivals lasted four seconds; a previously available handoff
		# stays available. A completed transfer never replays after migration.
		tt=tt*TEAM_DELAY/LEGACY_TEAM_DELAY if ss==HANDOFF else (TEAM_DELAY if ss>HANDOFF else 0.)
		handoff=TeamScene.GONE if ss>HANDOFF else 0.
	if int(d.version)>=2:
		if not d.get("line") is Dictionary:return false
		var line:Dictionary=d.line
		if not number(line.get("remaining")) or not number(line.get("stroke")) or not whole(line.get("retrieval")):return false
		if not saved_point(line.get("from")) or not saved_point(line.get("to")) or not line.get("hit") is bool:return false
		left=float(line.remaining);stroke=float(line.stroke);reels=int(line.retrieval);hit=line.hit
		start=Vector3(line.from[0],line.from[1],line.from[2]);end=Vector3(line.to[0],line.to[1],line.to[2])
		if left<0. or left>FLIGHT_LENGTH or stroke<0. or stroke>STROKE_DURATION or reels< -1 or reels>RETRIEVAL_STEPS:return false
		if left>0. and (ss!=AIM or reels!=-1 or aa<=mm):return false
		if reels>=0 and (ss!=AIM or hit or mm<1 or pp!=0):return false
		if (stroke>0. and reels<1) or (reels==RETRIEVAL_STEPS and stroke<=0.):return false
	stage=ss;pulls=pp;attempts=aa;missed=mm;team_time=tt;transfer_time=handoff;events.assign(d.events)
	flight_time=left;flight_from=start;flight_to=end;flight_hit=hit;retrieval_steps=reels;stroke_time=stroke
	rope_buffer.clear_surfaces();refresh();return true
