extends Node3D
# Stage 01 playable morning. Later day stages intentionally not yet shipped.
const Player=preload("res://actors/player.gd")
const World=preload("res://world/cabin_world.gd")
const State=preload("res://missions/day_01/day_state.gd")
const Objectives=preload("res://missions/day_01/objective_controller.gd")
const Tx=preload("res://interactions/action_transaction.gd")
const Saves=preload("res://data/save_service.gd")
const Rescue=preload("res://missions/day_01/rescue_controller.gd")
const Evening=preload("res://missions/day_01/evening_controller.gd")
const MainMenu=preload("res://ui/main_menu.gd")
const InteractionSelector=preload("res://interactions/interaction_selector.gd")
const InteractionPreferences=preload("res://interactions/interaction_profile.gd")
const InteractionSettings=preload("res://ui/interaction_settings.gd")
const FreePlacement=preload("res://interactions/free_item_placement.gd")
const Household=preload("res://missions/day_01/household_controller.gd")
var household:=Household.new()
var household_reach:=preload("res://missions/day_01/household_reach.gd").new()
var selector:=InteractionSelector.new()
var interaction_profile:=InteractionPreferences.new()
var interaction_menu:PanelContainer
var free_items:FreeItemPlacement
const DUTY_CALL_DELAY:=90.0
var rescue:OutpostLakeRescue
var evening:EveningController
var main_menu:CanvasLayer
var state:=State.new()
var departure:DepartureController
var tx:=Tx.new()
var cabin:CabinWorld
var player:OutpostPlayer
var body:NathanBodyVisual
var surface_check_timer:=0.
var hand:Node3D
var left_hand:Node3D
var hold:Node3D
var overlay:CanvasLayer
var hint:Label
var objective:Label
var optional_routine:Label
var vehicle_help:Label
var subtitle:Label
var notice:Label
var cross:Label
var map_panel:PanelContainer
var map_label:Label
var field_hud:Control
var pause_panel:PanelContainer
var graphics_menu:OutpostGraphicsMenu
var headlamp:RescueHeadlamp
var headlamp_binding_button:Button
var rebinding_headlamp:=false
var settings_panel:PanelContainer
var settings_widgets:Dictionary={}
var inspecting:=false
var inspect_rotation:=Vector2.ZERO
var drag_id:=""
var drag_amount:=0.
var drag_from_porch:=false
var drag_hand_elapsed:=0.
var hand_clearance:Node3D
var action_kind:=""
var action_time:=0.0
var action_ticket:=0
var current_target:=""
var hand_tween:Tween
var pickup_tween:Tween
var pickup_node:Node3D
var pickup_dest:=Vector3.ZERO
var hold_time:=0.0
var call_delay:=0.0
var radio_repeat:=0.0
var notice_time:=0.0
var subtitle_time:=0.0
var map_open:=false
var paused:=false
var pointer_block:=false
var alarm_sound:AudioStreamPlayer3D
var radio_sound:AudioStreamPlayer3D
var brew_sound:AudioStreamPlayer3D
var click_sound:AudioStreamPlayer3D
var cabin_wind:=preload("res://audio/cabin_wind_mix.gd").new()
var foot_mix:=preload("res://audio/foot_contact_mix.gd").new()
var save_path:=Saves.PATH
# Scripted world milestones must never cancel an unrelated player transaction.
var autosave_pending:=false
var shutting_down:=false
var initial_positions:Dictionary={}
var trace:Array[String]=[]
const TITLE={"alarm":"Будильник","blanket":"Одеяло","sit":"Край кровати","cabinet":"Шкафчик","mug":"Эмалированная кружка","holder":"Держатель фильтра","paper":"Бумажный фильтр","jar":"Банка кофе","spoon":"Мерная ложка","jug":"Кувшин","lid":"Крышка бака","brewer":"Кофеварка","plate":"Под носик","prep":"Подготовка фильтра","holder_socket":"Гнездо держателя","counter":"Столешница","mic":"Тангента","mic_hook":"Держатель рации","radio_station":"Рация","map":"Карта долины","postcard":"Открытка","desk":"Письменный стол","sill":"Подоконник","entry":"Входная дверь","lamp":"Фонарь крыльца"}
signal boot_progress(detail:String)
signal boot_ready
func boot_step(detail:String)->void:
	boot_progress.emit(detail)
	await get_tree().process_frame

func _ready()->void:
	get_tree().auto_accept_quit=false
	cabin=World.new();cabin.name="CabinWorld"
	var boot_args:=OS.get_cmdline_user_args();var scripted:=false
	for a in boot_args:
		if a.begins_with("--qa") or a.begins_with("--capture") or a=="--benchmark-preview":scripted=true
	if not scripted:cabin.visual_profile.load_file()
	if "--detail-high" in boot_args:cabin.visual_profile.choose(2)
	for a in boot_args:
		if a.begins_with("--profile="):cabin.visual_profile.choose(int(a.trim_prefix("--profile=")))
	for a in boot_args:
		if a.begins_with("--render-scale="):
			var raw_scale:=a.trim_prefix("--render-scale=")
			if raw_scale.is_valid_float() and is_finite(float(raw_scale)):cabin.visual_profile.values.render_scale=clampf(float(raw_scale),.65,1.)
	if not scripted:cabin.visual_profile.initial_video()
	add_child(cabin)
	var from_boot:=has_meta(&"boot_request")
	if from_boot:
		await cabin.make_staged(boot_step)
		await boot_step("Экипировка Натана")
	else:cabin.make()
	player=Player.new();player.name="NathanReed";add_child(player);headlamp=RescueHeadlamp.new();headlamp.name="RescueHeadlamp";player.camera.add_child(headlamp);player.camera.far=float(cabin.visual_profile.values.far);player.position=Vector3(-1.85,0,-1.0);player.eye.position=Vector3(-1.10,.91,-.70);player.aim_at(cabin.targets.alarm.global_position)
	body=NathanBodyVisual.new();body.name="PhysicalBodyVisual";player.add_child(body);body.position.z=.04;body.attach_headlamp_visual(headlamp.model)
	hand_clearance=Node3D.new();hand_clearance.name="ReachClearance";player.camera.add_child(hand_clearance)
	hand=Node3D.new();hand.name="RightHand";hand_clearance.add_child(hand);hand.position=Vector3(.255,-.17,-.57);var bare:=cabin.asset("hand_right_stage15" if body.reconstructed else "hand_right",Vector3.ZERO,hand);bare.name="hand_right"
	if body.reconstructed:
		left_hand=Node3D.new();left_hand.name="LeftHand";hand_clearance.add_child(left_hand);left_hand.position=Vector3(-.25,-.21,-.57);left_hand.scale.x=-1.;left_hand.visible=false
		var left_bare:=cabin.asset("hand_right_stage15",Vector3.ZERO,left_hand);left_bare.name="hand_left"
	share_character_skin()
	hold=Node3D.new();hold.name="Grip";hand.add_child(hold);hold.position=Vector3(-.03,.035,-.08)
	for id in state.slots:initial_positions[id]=cabin.objects[id].global_position
	if from_boot:await boot_step("Связь и спасательная группа")
	make_ui();make_sound();departure=DepartureController.new();departure.setup(self);rescue=Rescue.new();rescue.setup(self);evening=Evening.new();evening.setup(self)
	if body.reconstructed:
		for garment in ["parka","trousers","boot_l","boot_r","glove_l","glove_r"]:body.bind_weather_tree(cabin.objects.get(garment),garment,garment.begins_with("glove"))
		body.bind_weather_tree(departure.gear_glove,"glove_r",true)
		body.bind_weather_tree(departure.left_gear_glove,"glove_l",true)
		for i in range(departure.ride_hands.size()):body.bind_weather_tree(departure.ride_hands[i],"glove_r" if i==0 else "glove_l",true)
	free_items=FreePlacement.new();free_items.setup(self)
	if not InputMap.has_action("cycle_target"):InputMap.add_action("cycle_target");var ev:=InputEventKey.new();ev.physical_keycode=KEY_TAB;InputMap.action_add_event("cycle_target",ev)
	interaction_profile.load_from();interaction_profile.apply_input_bindings();selector.configure(interaction_profile)
	interaction_menu=InteractionSettings.new();overlay.add_child(interaction_menu);interaction_menu.setup(interaction_profile)
	interaction_menu.applied.connect(func():selector.configure(interaction_profile);interaction_profile.invalidate_hint_cache();departure.sync_vehicle_preferences())
	interaction_menu.closed.connect(func():
		if is_instance_valid(main_menu) and main_menu.active:main_menu.show_home()
		else:pause_panel.show())
	refresh();alarm_sound.play()
	var args:=OS.get_cmdline_user_args()
	if "--qa" in args or "--qa-stage02" in args or "--qa-stage03" in args or "--qa-stage04" in args or "--qa-stage05" in args or "--qa-stage07" in args:
		save_path="user://outpost7_qa.json";call_deferred("qa")
	elif "--capture" in args:call_deferred("capture")
	elif "--capture-stage02" in args:call_deferred("capture_stage02")
	elif "--capture-stage03" in args:call_deferred("capture_stage03")
	elif "--capture-stage04" in args:call_deferred("capture_stage04")
	elif "--capture-stage05" in args:call_deferred("capture_stage05")
	elif "--capture-stage06-hand" in args:call_deferred("capture_stage06_hand")
	elif "--benchmark-preview" in args:call_deferred("benchmark_preview")
	elif "--resume" in args:restore_game()
	elif "--smoke" in args:call_deferred("shutdown",0)
	elif "--capture-menu" in args:
		main_menu=MainMenu.new();add_child(main_menu);main_menu.setup(self);main_menu.capture_title()
	elif from_boot:
		if bool(get_meta(&"boot_request")):restore_game()
		remove_meta(&"boot_request")
		set_pause(false);refresh()
		boot_ready.emit()
	elif not scripted and DisplayServer.get_name().to_lower()!="headless":
		main_menu=MainMenu.new();add_child(main_menu);main_menu.setup(self)
func share_character_skin()->void:
	# Share the refined maps across body, right and left view rigs, not per-instance copies.
	var h:=body.find_child("ShadowHead",true,false) as MeshInstance3D
	if h==null:return
	var hm:=h.get_active_material(0) as StandardMaterial3D
	if hm==null or hm.albedo_texture==null:return
	for root_hand in [hand,left_hand]:
		if not is_instance_valid(root_hand):continue
		var r:=root_hand.find_child("Stage15_BareHand" if body.reconstructed else "NathanRightHand",true,false) as MeshInstance3D
		if r==null:continue
		var rm:=r.get_active_material(0) as StandardMaterial3D
		if rm==null:continue
		rm.albedo_texture=hm.albedo_texture
		if hm.normal_texture!=null:rm.normal_texture=hm.normal_texture;rm.normal_enabled=hm.normal_enabled
		if body.reconstructed:rm.normal_scale=hm.normal_scale;rm.roughness_texture=hm.roughness_texture;rm.roughness=hm.roughness;rm.roughness_texture_channel=hm.roughness_texture_channel
func ui_label(p:Control,rect:Vector4,size:int,color:Color=Color.WHITE)->Label:
	var l:=Label.new();p.add_child(l);l.set_anchors_preset(Control.PRESET_TOP_LEFT);l.position=Vector2(rect.x,rect.y);l.size=Vector2(rect.z,rect.w);l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color);l.add_theme_color_override("font_shadow_color",Color(0,0,0,.8));l.add_theme_constant_override("shadow_offset_x",1);l.add_theme_constant_override("shadow_offset_y",2);l.mouse_filter=Control.MOUSE_FILTER_IGNORE;return l
func make_ui()->void:
	overlay=CanvasLayer.new();add_child(overlay);var root:=Control.new();root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_IGNORE;overlay.add_child(root)
	objective=ui_label(root,Vector4(28,20,1100,52),17,Color(.92,.93,.91));objective.anchor_right=1.;objective.offset_right=-28.;objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	optional_routine=ui_label(root,Vector4(28,69,1100,31),15,Color(.72,.79,.84));optional_routine.anchor_right=1.;optional_routine.offset_right=-28.;optional_routine.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;optional_routine.hide()
	notice=ui_label(root,Vector4(28,103,1200,48),17,Color(1,.80,.52));notice.anchor_right=1.;notice.offset_right=-28.;notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	vehicle_help=ui_label(root,Vector4(0,0,100,60),16,Color(.91,.93,.94));vehicle_help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);vehicle_help.offset_left=28.;vehicle_help.offset_right=-28.;vehicle_help.offset_top=-126.;vehicle_help.offset_bottom=-54.;vehicle_help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;vehicle_help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;vehicle_help.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;vehicle_help.hide()
	for layer in [objective,optional_routine,vehicle_help,notice]:
		layer.add_theme_constant_override("outline_size",4);layer.add_theme_color_override("font_outline_color",Color(.015,.023,.032,.88))
	cross=Label.new();root.add_child(cross);cross.set_anchors_preset(Control.PRESET_CENTER);cross.position=Vector2(-9,-12);cross.text="·";cross.add_theme_font_size_override("font_size",26);cross.modulate=Color(1,1,1,.85)
	hint=Label.new();root.add_child(hint);hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);hint.offset_left=-560;hint.offset_right=560;hint.offset_top=-96;hint.offset_bottom=-45;hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;hint.add_theme_font_size_override("font_size",20);hint.add_theme_color_override("font_shadow_color",Color.BLACK);hint.add_theme_constant_override("shadow_offset_y",2)
	subtitle=Label.new();root.add_child(subtitle);subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);subtitle.offset_left=-550;subtitle.offset_right=550;subtitle.offset_top=-51;subtitle.offset_bottom=-8;subtitle.add_theme_font_size_override("font_size",18);subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;subtitle.add_theme_color_override("font_shadow_color",Color.BLACK);subtitle.add_theme_constant_override("shadow_offset_y",2)
	map_panel=PanelContainer.new();root.add_child(map_panel);map_panel.set_anchors_preset(Control.PRESET_CENTER);map_panel.offset_left=-310;map_panel.offset_right=310;map_panel.offset_top=-190;map_panel.offset_bottom=190;map_panel.hide();var mv:=VBoxContainer.new();map_panel.add_child(mv);map_label=Label.new();mv.add_child(map_label);map_label.add_theme_font_size_override("font_size",22);map_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;map_label.text="КАРТА ДОЛИНЫ ОЛДЕР-РИЧ\n\nПОСТ № 7           ↘\n      Синие вехи         ↙\n      Веха 3 • Старый спуск\n════════════ ОЗЕРО ЛУН ════════════\n\nЛКМ — отметить район   E — убрать карту";map_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	pause_panel=PanelContainer.new();root.add_child(pause_panel);pause_panel.set_anchors_preset(Control.PRESET_CENTER);pause_panel.offset_left=-210;pause_panel.offset_right=210;pause_panel.offset_top=-194;pause_panel.offset_bottom=194;pause_panel.hide();var pv:=VBoxContainer.new();pause_panel.add_child(pv)
	var title:=Label.new();title.text="Пауза";title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;title.add_theme_font_size_override("font_size",23);pv.add_child(title)
	for label in ["Продолжить","Камера и управление","Графика","Сохранить · F5","Загрузить · F9","Выйти"]:
		var button:=Button.new();button.text=label;button.custom_minimum_size.y=42;pv.add_child(button)
		match label:
			"Продолжить":button.pressed.connect(func():set_pause(false))
			"Камера и управление":button.pressed.connect(open_control_settings)
			"Графика":button.pressed.connect(func():pause_panel.hide();graphics_menu.open())
			"Сохранить · F5":button.pressed.connect(save_game)
			"Загрузить · F9":button.pressed.connect(restore_game)
			"Выйти":button.pressed.connect(func():shutdown(0))
	var desc:=Label.new();desc.text="Глава I   /   Тёплое окно";desc.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;pv.add_child(desc)
	make_control_settings(root)
	graphics_menu=OutpostGraphicsMenu.new();root.add_child(graphics_menu);graphics_menu.setup(cabin,player);graphics_menu.closed.connect(func():pause_panel.show())
	var inter_button:=Button.new();inter_button.text="Взаимодействие";pv.add_child(inter_button);inter_button.pressed.connect(open_interaction_settings)
	field_hud=preload("res://ui/field_hud.gd").finish_layout(self,root,pv,title,desc)
func open_interaction_settings()->void:
	if interaction_menu==null:return
	if is_instance_valid(main_menu) and main_menu.active:main_menu.mode="interaction";main_menu.menu_root.hide()
	pause_panel.hide();settings_panel.hide();graphics_menu.hide();overlay.show()
	interaction_menu.open()
func make_control_settings(root:Control)->void:
	preload("res://ui/camera_controls_builder.gd").build(self,root)
func fill_controls(defaults:=false)->void:
	preload("res://ui/camera_controls_builder.gd").fill(self,defaults)
func open_control_settings()->void:
	fill_controls();pause_panel.hide();settings_panel.show()
func close_control_settings()->void:
	rebinding_headlamp=false;headlamp_binding_button.text="Налобный фонарь: "+OS.get_keycode_string(headlamp.binding)+" (изменить)";settings_panel.hide();pause_panel.show()
func apply_control_settings()->void:
	player.sensitivity=settings_widgets.x.value;player.sensitivity_y=settings_widgets.y.value;player.horizontal_fov=settings_widgets.fov.value;player.bob_strength=settings_widgets.bob.value;player.alt_return=settings_widgets["return"].value;player.look_mode=settings_widgets.mode.selected;player.invert_y=settings_widgets.invert.button_pressed;player.dynamic_fov=settings_widgets.dynamic.button_pressed;player.save_settings();player.camera.fov=player.horizontal_fov;cabin.sled.ride_camera.fov=departure.target_fov();close_control_settings()
func make_sound()->void:
	for name in ["Voice","Radio","Engine","Weather","Foley","Indoor","UI"]:
		if AudioServer.get_bus_index(name)<0:AudioServer.add_bus();AudioServer.set_bus_name(AudioServer.bus_count-1,name)
	alarm_sound=audio_at("alarm",cabin.objects.alarm.global_position,"Indoor",-14)
	radio_sound=audio_at("radio",cabin.objects.radio_station.global_position,"Radio",-14)
	brew_sound=audio_at("brew",cabin.objects.brewer.global_position,"Indoor",-22)
	click_sound=audio_at("click",player.global_position,"Foley",-18)
	cabin_wind.setup(self,cabin.objects.entry.to_global(Vector3(.04,1.10,.51)))
	foot_mix.setup(self);cabin.sled.audio.bus="Engine"
func audio_at(name:String,p:Vector3,bus:String,db:float)->AudioStreamPlayer3D:
	var a:=AudioStreamPlayer3D.new();a.stream=load("res://audio/"+name+".wav");a.position=p;a.bus=bus;a.volume_db=db;a.max_distance=9;a.unit_size=1;add_child(a);return a
func message(text:String)->void:
	notice.text=text;notice_time=3.0
func say(text:String,seconds:=5.0)->void:
	subtitle.text=text;subtitle_time=seconds
func set_pause(on:bool)->void:
	if is_instance_valid(field_hud):field_hud.visible=not on
	paused=on;pause_panel.visible=on;settings_panel.hide();if graphics_menu.visible:graphics_menu.hide()
	finish_inspect();finish_drag();player.look_enabled=not on and not map_open and not departure.riding;player.active=state.bed==4 and state.seated_id=="" and not on and not map_open and not departure.riding;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED;pointer_block=true
	if departure!=null:departure.pause(on)
func set_map(on:bool)->void:
	map_open=on;map_panel.visible=on;player.look_enabled=not on and not paused;player.active=state.bed==4 and state.seated_id=="" and not on and not paused;pointer_block=true
	map_label.text="КАРТА ДОЛИНЫ ОЛДЕР-РИЧ\n\nПОСТ № 7           ↘\n      Синие вехи         ↙\n      Веха 3 • Старый спуск"+("  ✓" if state.map_marked else "")+"\n════════════ ОЗЕРО ЛУН ════════════\n\n"+("Район отмечен. E — убрать карту" if state.map_marked else "ЛКМ — отметить район   E — убрать карту")
func interaction_context()->Dictionary:
	var held:=state.held
	if held=="mug":return {"plate":1.0,"desk":.65,"counter":.65,"sill":.5}
	if held=="holder":return {"prep":1.0,"holder_socket":1.0}
	if held=="mic":return {"mic_hook":1.0}
	if held=="paper" or held=="spoon":return {"holder":1.0,"jar":.7,"counter":.4}
	if held=="jug":return {"lid":1.0,"counter":.5}
	if departure!=null and departure.gear.held!="":return {"gear_bench":.8,"bag":.8,"cargo_rack":.7}
	return {}
func ray_target()->String:
	return selector.select(player.camera,cabin.targets,interaction_context())
func activation_target()->String:
	return selector.activation_target(player.camera,cabin.targets,interaction_context())
func select_next_target(step:int=1)->void:
	selector.cycle(player.camera,cabin.targets,step,interaction_context())
func _input(e:InputEvent)->void:
	if interaction_menu!=null and interaction_menu.visible:return
	if is_instance_valid(main_menu) and main_menu.blocks_game_input(e):return
	if e is InputEventKey and e.echo:return
	if rebinding_headlamp and e is InputEventKey and e.pressed:
		if e.physical_keycode==KEY_ESCAPE:rebinding_headlamp=false
		elif headlamp.bind_key(e.physical_keycode):rebinding_headlamp=false
		if not rebinding_headlamp:headlamp_binding_button.text="Налобный фонарь: "+OS.get_keycode_string(headlamp.binding)+" (изменить)"
		else:headlamp_binding_button.text="Клавиша занята. Нажмите другую."
		get_viewport().set_input_as_handled();return
	if e.is_action_pressed("pause"):
		if graphics_menu.visible:graphics_menu.close()
		elif settings_panel.visible:close_control_settings()
		elif map_open:set_map(false)
		else:set_pause(not paused)
		get_viewport().set_input_as_handled();return
	if e.is_action_pressed("save"):finish_drag();finish_inspect();save_game();return
	if e.is_action_pressed("load_save"):finish_drag();finish_inspect();restore_game();return
	if paused:return
	if not departure.riding and e.is_action_pressed("cycle_target"):
		select_next_target();get_viewport().set_input_as_handled();return
	if not departure.riding and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not inspecting:
		var step:=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		if free_items!=null and state.held in FreeItemPlacement.ITEMS:free_items.rotate(float(step))
		else:select_next_target(step)
		get_viewport().set_input_as_handled();return
	if e.is_action_pressed("headlamp"):
		if not headlamp.mounted:message("Сначала наденьте шлем спасателя.")
		else:headlamp.cycle();message("Налобный фонарь: "+RescueHeadlamp.MODES[headlamp.mode])
		get_viewport().set_input_as_handled();return
	if departure!=null and departure.riding:
		departure.input(e);get_viewport().set_input_as_handled();return
	if e.is_action_pressed("cancel"):
		if map_open:set_map(false)
		elif drag_id!="":finish_drag()
		else:cancel_action()
		return
	if pointer_block and (e is InputEventMouseButton):
		if not e.pressed:pointer_block=false
		return
	if map_open:
		if e.is_action_pressed("interact") or e.is_action_pressed("map"):set_map(false)
		elif e.is_action_pressed("primary"):mark_map()
		return
	if inspecting:
		if e is InputEventMouseMotion:
			inspect_rotation+=e.screen_relative*.008;hold.rotation=Vector3(clampf(inspect_rotation.y,-PI,PI),inspect_rotation.x,0)
		elif e.is_action_released("secondary"):finish_inspect()
		get_viewport().set_input_as_handled();return
	if drag_id!="":
		if e is InputEventMouseMotion:move_drag(e.screen_relative)
		elif e.is_action_released("primary"):finish_drag()
		get_viewport().set_input_as_handled();return
	if state.bed==4 and tx.active_id==0:
		if e.is_action_pressed("secondary") and (state.held!="" or departure.gear.held!=""):
			start_inspect();get_viewport().set_input_as_handled();return
		if e.is_action_pressed("primary") and state.held=="" and departure.gear.held=="" and activation_target() in ["entry","cabinet","lid"]:
			start_drag(activation_target());get_viewport().set_input_as_handled();return
	for kind in ["interact","place","primary","secondary","radio","stand","map","drop"]:
		if e.is_action_pressed(kind):
			if kind=="stand" and state.bed==4 and state.seated_id=="" and not player.kneeling:player.request_step();return
			if kind=="stand" and player.kneeling:player.kneeling=false;return
			var target_id:=activation_target()
			if target_id=="" and current_target!="" and kind=="interact" and resolve(kind,"")=="":message("Подойдите ближе.");return
			perform(kind,target_id);return
	if e.is_action_released("primary"):
		if action_kind=="sip" and hold_time<.65:cancel_action()
		if action_kind=="pour":cancel_action()
func _notification(what:int)->void:
	if has_meta(&"boot_request"):return # The title owns focus and close until all controllers exist.
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(player) and not ("--qa" in OS.get_cmdline_user_args() or "--qa-stage02" in OS.get_cmdline_user_args() or "--capture" in OS.get_cmdline_user_args() or "--capture-stage02" in OS.get_cmdline_user_args()):
		cancel_action()
		for a in ["forward","back","left","right","run","primary","secondary","crouch","freelook","fast_walk","slow_walk","kneel"]:Input.action_release(a)
		set_pause(true)
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(player):shutdown(0)
func start_inspect()->void:
	inspecting=true;inspect_rotation=Vector2.ZERO;player.look_enabled=false
func finish_inspect()->void:
	if not inspecting:return
	inspecting=false;hold.rotation=Vector3.ZERO;inspect_rotation=Vector2.ZERO;player.look_enabled=not paused and not map_open and not departure.riding
func door_amount(id:String)->float:
	var value:=1. if (state.entry_open if id=="entry" else state.cabinet_open if id=="cabinet" else state.lid_open) else 0.
	return float(state.door_fractions.get(id,value))
func set_door_amount(id:String,amount:float)->bool:
	var obj:Node3D=cabin.objects[id];var angle:=amount*(-1.48 if id=="entry" else -1.42 if id=="cabinet" else -1.2)
	# Analytic swept-door collision against the capsule, across intermediate angles,
	# prevents dragging a door through the player. Other world geometry still uses its actual collider.
	if id!="lid":
		var prev:=door_amount(id)
		for j in range(1,7):
			var a:=lerpf(prev,amount,float(j)/6.)*(-1.48 if id=="entry" else -1.42)
			var local:=Basis(Vector3.UP,a).inverse()*(player.global_position-obj.global_position)
			var centre:=Vector3(0,1.04,.51) if id=="entry" else Vector3(.49,0,0)
			var extent:=Vector3(.0375,1.04,.51) if id=="entry" else Vector3(.495,.328,.0225)
			if absf(local.x-centre.x)<extent.x+.26 and absf(local.z-centre.z)<extent.z+.26 and local.y+player.stance_height>centre.y-extent.y and local.y<centre.y+extent.y:return false
	state.door_fractions[id]=amount
	match id:
		"entry":state.entry_open=amount>.75;obj.rotation.y=angle
		"cabinet":state.cabinet_open=amount>.65;obj.rotation.y=angle;cabin.set_target_enabled("mug",state.slots.mug!="cupboard" or state.cabinet_open)
		"lid":state.lid_open=amount>.75;obj.rotation.x=angle
	return true
func start_drag(id:String)->void:
	household_reach.stop(self)
	drag_from_porch=id=="entry" and cabin.objects.entry.to_local(player.camera.global_position).x>0.
	drag_id=id;drag_amount=door_amount(id);player.look_enabled=false
	drag_hand_elapsed=0.
	if body.reconstructed:
		if hand_tween!=null and hand_tween.is_running():hand_tween.kill()
		hand.show();departure.refresh_stage09_pose()
	else:animate_hand(true,"door")
func door_grasp_point(id:String)->Vector3:
	# Local centers from the actual door GLB handle geometry (not the broader selection spheres).
	# The reservoir has no separate handle; grasp its front edge.
	var model:Node3D=cabin.objects[id]
	if id=="entry":
		# Lock the contacted face throughout a drag, even when the hinge rotates.
		var outer:=drag_from_porch if drag_id==id else model.to_local(player.camera.global_position).x>0.
		return model.to_global(CabinWorld.ENTRY_OUTER_GRASP if outer else CabinWorld.ENTRY_INNER_GRASP)
	var local:=Vector3(.880,.005,.040) if id=="cabinet" else Vector3(0.,.006,.052)
	return model.to_global(local)
func active_drag_rig()->Skeleton3D:
	var pose:HandPoseBlend=departure.worn_pose if departure.gear.slots.glove_r=="worn" else departure.bare_pose
	return pose.rig
func drag_grasp_world()->Vector3:
	var rig:=active_drag_rig()
	if not is_instance_valid(rig):return hold.global_position
	var index:=rig.find_bone("Index_2");var thumb:=rig.find_bone("Thumb_2")
	if index<0 or thumb<0:return hold.global_position
	var a:=rig.get_bone_global_pose(index).origin;var b:=rig.get_bone_global_pose(thumb).origin
	return rig.to_global(a.lerp(b,.40))
func constrain_hand_reach(local:Vector3)->Vector3:
	return Vector3(clampf(local.x,-.32,.52),clampf(local.y,-.52,.23),clampf(local.z,-.81,-.29))
func track_drag_hand(dt:float)->void:
	if drag_id=="" or not body.reconstructed:return
	drag_hand_elapsed+=dt
	# One final contact solver after the authored finger blend has been evaluated.
	# Keep the real upper arm off the optical axis rather than translating a straight
	# sleeve through the camera. The two-bone solve preserves the limb lengths.
	var goal:=door_grasp_point(drag_id)
	var from:=player.camera.global_position
	var ray:=PhysicsRayQueryParameters3D.create(from,goal,1,[player.get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and not cabin.objects[drag_id].is_ancestor_of(hit.collider):
		goal=hit.position-(goal-from).normalized()*.04
	var rig:=active_drag_rig()
	if not is_instance_valid(rig):return
	var upper:=rig.find_bone("UpperArm");var lower:=rig.find_bone("Forearm");var palm:=rig.find_bone("Palm")
	if upper<0 or lower<0 or palm<0:return
	var palm_pose:=rig.get_bone_global_pose(palm)
	var t:=smoothstep(0.,.24,drag_hand_elapsed)
	# Align the transverse finger axis to the existing handle shaft/edge. Choose the
	# nearer direction, avoiding a sudden 180-degree wrist flip.
	var finger_side:Vector3=rig.get_bone_global_pose(rig.find_bone("Little_1")).origin-rig.get_bone_global_pose(rig.find_bone("Index_1")).origin
	var local_axis:=Vector3.UP if drag_id=="cabinet" else Vector3.FORWARD if drag_id=="entry" else Vector3.RIGHT
	var handle_axis:Vector3=rig.global_basis.inverse()*cabin.objects[drag_id].global_basis*local_axis
	if finger_side.dot(handle_axis)<0.:handle_axis=-handle_axis
	var twist:=Quaternion.IDENTITY
	if finger_side.length_squared()>.00001:twist=Quaternion.IDENTITY.slerp(Quaternion(finger_side.normalized(),handle_axis.normalized()),t)
	var grip_offset:=rig.to_local(drag_grasp_world())-palm_pose.origin
	var target_local:=rig.to_local(goal)-twist*grip_offset
	var reach:=player.camera.to_local(rig.to_global(target_local))
	# At the edge of reach lean the shoulder forward by at most 12 cm.
	var lean:=clampf((-reach.z-.48)*.55,0.,.12)
	var shoulder_world:=player.camera.to_global(Vector3(.255,-.27,-.17-lean))
	# Pushing from the porch sends the handle away. Let the shoulder follow
	# the grip by a small, bounded torso lean; never stretch the arm bones.
	if drag_id=="entry" and drag_from_porch:
		var to_wrist:=rig.to_global(target_local)-shoulder_world
		var span:=rig.get_bone_rest(lower).origin.length()+rig.get_bone_rest(palm).origin.length()
		shoulder_world+=to_wrist.normalized()*clampf(to_wrist.length()-span+.005,0.,.09)*t
	var pole_world:=shoulder_world+player.camera.global_basis*Vector3(.20,-.25,.04)
	var shoulder:=rig.get_bone_global_pose(upper).origin.lerp(rig.to_local(shoulder_world),t) if t<1. else rig.to_local(shoulder_world)
	var wrist:=palm_pose.origin.lerp(target_local,t) if t<1. else target_local
	DriverArmIK.solve(rig,upper,lower,palm,shoulder,wrist,rig.to_local(pole_world),Basis(twist)*palm_pose.basis,rig.get_bone_global_rest(upper).basis,rig.get_bone_global_rest(lower).basis)
func move_drag(delta:Vector2)->void:
	var v:=clampf(drag_amount+(delta.x-delta.y*.35)*.005,0.,1.)
	if set_door_amount(drag_id,v):drag_amount=v
func finish_drag()->void:
	if drag_id=="":return
	drag_id="";player.look_enabled=not paused and not map_open and not departure.riding;animate_hand(false,"door")
func perform(kind:String,id:String)->bool:
	if paused or map_open or tx.active_id!=0:return false
	if pickup_tween!=null and pickup_tween.is_running():pickup_tween.kill();if_done_pickup()
	var act:=resolve(kind,id)
	if act.begins_with("!"):message(act.substr(1));return false
	if act=="":return false
	action_ticket=tx.begin(act,id,state.held);action_kind=act;action_time=0;hold_time=0
	household_reach.begin(self,id,act)
	trace.append("begin:"+act+":"+id)
	if act=="pour" or act=="sip":animate_hand(true,act);return true
	animate_hand(true,act)
	return true
func legacy_route_test()->bool:
	# Old isolated route/regression tests retain their original scope; normal play and
	# full-day QA must complete the actual rescue before returning.
	var args:=OS.get_cmdline_user_args()
	return "--qa-stage07" not in args and ("--qa-stage02" in args or "--capture-stage02" in args or "--capture-stage03" in args or "--capture-stage05" in args or "--capture-stage06-hand" in args)
func resolve(kind:String,id:String)->String:
	if kind=="interact" and id=="alarm" and not state.events.has("alarm_off"):return "wake_alarm"
	if state.seated_id!="":
		if kind=="stand":return "free_stand"
		if kind=="interact" and id in ["house_switch","bedside_switch","desk_switch","kitchen_switch"]:pass
		else:return "!Встаньте или продолжайте отдыхать."
	if state.bed<4:
		if kind=="stand":return "stand_bed"
		if kind=="primary" and id=="blanket" and not state.events.has("blanket_folded"):return "fold_blanket"
		if kind=="interact" and id=="sit":return "sit_bed"
		if kind=="interact" and id=="bedside_switch":return "toggle_bedside"
		return "!Встаньте или сядьте, чтобы дотянуться."
	var held:=state.held
	if household!=null:
		var house_act:=household.resolve(kind,id,held=="" and departure.gear.held=="")
		if house_act!="":return house_act
	if evening!=null:
		var evening_act:=evening.resolve(kind,id)
		if evening_act!="":return evening_act
	if rescue!=null:
		
		var rescue_act:=rescue.resolve(kind,id)
		if rescue_act!="":return rescue_act
	if id=="house_switch" and kind=="interact" and held=="":return "toggle_house_light"
	if kind=="interact" and id in ["bedside_switch","desk_switch","kitchen_switch"] and held=="":return "toggle_"+id.trim_suffix("_switch")
	if kind=="interact" and id in ["chair_desk","chair_window","sit"] and held=="" and departure.gear.held=="":return "free_sit"
	if kind=="interact" and id=="blanket" and held=="" and departure.gear.held=="":return "free_lie"
	if id=="dash_snow" and kind=="primary" and held=="" and departure.gear.held=="":return "clear_dash_snow" if not departure.gear.dash_cleared else ""
	if departure!=null:
		var gear_act:=departure.resolve(kind,id)
		if gear_act!="":return gear_act
	if kind=="radio":
		if held!="mic" and departure.gear.slots.portable_radio!="worn":return "!Возьмите тангенту рации или наденьте нагрудную рацию."
		if evening.complete:return "!Дежурство завершено. Новых вызовов нет."
		if not state.call_emitted:return "!Канал дежурства пока свободен."
		if not state.call_ack:return "answer"
		if state.map_marked and not state.support_requested:return "support"
		return "!Мэй на связи. Сначала отметьте район на карте." if not state.map_marked else "!Группа оповещена."
	if kind=="map" or (kind=="interact" and id=="map"):
		if held!="":return "!Освободите руку, чтобы развернуть карту."
		if id!="map" and kind=="interact":return ""
		return "show_map"
	if kind=="interact" and id=="faucet":return "toggle_tap"
	if kind=="primary":
		if id=="sink":
			if held=="jug":return "refill_jug" if state.tap_on else "!Откройте воду."
			if held=="mug":
				if state.tap_on and state.coffee_level<.001 and state.mug_water<.99:return "fill_mug_water"
				if state.coffee_level>.001 or state.mug_water>.001:return "empty_mug"
		if held=="mug":return "sip" if state.coffee_level+state.mug_water>.001 else "!Кружка пока пуста."
		if held=="jug":return "pour" if id=="lid" and state.lid_open and state.jug_water>0 and state.water<.999 else "!Откройте крышку бака и поднесите кувшин."
		if held=="spoon":
			if id=="jar" and not state.spoon_loaded:return "scoop"
			if id=="holder" and state.slots.holder=="prep" and state.filter_in and state.spoon_loaded:return "grounds"
			return "!Нужен фильтр в держателе и кофе в ложке."
		if id=="brewer":
			if state.brew_started:return "stop_brew" if state.brew_progress<1 else "!Выньте держатель и подготовьте свежий фильтр."
			if state.coffee_level+state.mug_water>.001:return "!Сначала освободите кружку."
			if state.slots.mug!="plate":return "!Поставьте кружку под носик."
			if state.slots.holder!="brewer" or not state.filter_in or not state.grounds_in:return "!Подготовьте фильтр и вставьте держатель."
			if state.water<.99 or state.lid_open:return "!Наполните бак и закройте крышку."
			return "brew"
	if kind=="place" and held!="":
		if held=="mug" and id=="plate":return "place_plate"
		if held=="holder" and id=="prep":return "place_prep"
		if held=="holder" and id=="holder_socket":return "place_holder"
		if held=="mic" and id=="mic_hook":return "place_mic"
		if held=="paper" and id=="holder" and state.slots.holder=="prep" and not state.filter_in:return "insert_filter"
		if id in ["counter","desk","sill"] and held in ["mug","spoon","jug","paper"]:return "place_surface"
		if free_items!=null:
			var act:=free_items.resolve(kind,id)
			if act!="":return act
		return "!Выберите подходящую поверхность."
	if kind=="drop" and free_items!=null:return free_items.resolve(kind,id)
	if kind=="interact":
		if id=="holder" and held=="paper" and state.slots.holder=="prep" and not state.filter_in:return "insert_filter"
		if id in ["cabinet","entry","lamp","lid","postcard"] and held=="":return "toggle_"+id
		if state.slots.has(id):
			if held!="":return "!Освободите руку."
			if id=="mug" and state.slots.mug=="cupboard" and not state.cabinet_open:return "!Откройте шкафчик."
			if id=="paper" and state.filter_in:return "!Фильтр уже установлен."
			if id=="holder" and not state.brew_started and state.grounds_in and state.brew_progress>0.:return "clean_filter"
			if id=="holder" and state.brew_started:
				if state.brew_progress>=1. or state.brew_started and state.water<=.001:return "clean_filter"
				return "!Сначала остановите кофеварку."
			return "pick"
	return ""
func animate_hand(on:bool,kind:String)->void:
	if hand_tween and hand_tween.is_running():hand_tween.kill()
	hand.visible=on or state.held!=""
	hand_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var dest:=Vector3(.21,-.18,-.46) if on else Vector3(.255,-.17,-.57)
	if on and body.reconstructed and tx.active_id!=0 and (kind.begins_with("house_") or kind in ["pick","gear_pick","toggle_entry","toggle_cabinet","toggle_lid","toggle_tap","toggle_house_light","toggle_bedside","toggle_desk","toggle_kitchen","brew","stop_brew","wake_alarm","place_plate","place_prep","place_holder","place_mic","place_surface","gear_load","gear_pack","gear_return"]):
		var id:String=tx.action.target
		if cabin.targets.has(id):
			var point:Vector3=door_grasp_point(id) if id=="entry" else cabin.targets[id].global_position
			if kind in ["pick","gear_pick"] and cabin.objects.has(id):point=cabin.objects[id].global_position
			if kind=="place_plate":point=Vector3(1.76,1.048,-1.865)
			elif kind=="place_prep":point=Vector3(1.42,.994,-1.91)
			elif kind=="place_holder":point=initial_positions.holder
			elif kind=="place_mic":point=initial_positions.mic
			elif kind=="place_surface":
				point.y-=.055
				if state.held=="spoon":point.x-=.22
				elif state.held=="jug":point.x+=.22
				elif state.held=="paper":point.z-=.18
			var slot_offset:=mug_grip_offset() if (id=="mug" or state.held=="mug") else Vector3.ZERO
			if kind.begins_with("gear_"):slot_offset=Vector3(-.06,-.10,-.04)
			var local:=hand_clearance.to_local(point)-hand.basis*(hold.position+hold.basis*slot_offset)
			# Retain the player's broad interaction window but never stretch the visible arm to unreachable objects.
			dest=constrain_hand_reach(local)
	if departure!=null and cabin.stage09_hand_preview:departure.refresh_stage09_pose()
	if kind=="sip" and on:dest=Vector3(.03,-.055,-.23)
	hand_tween.tween_property(hand,"position",dest,.24)
	if kind=="sip":hand_tween.parallel().tween_property(hand,"rotation:x",-.35 if on else 0.,.24)
	if not on:hand_tween.tween_callback(func():hand.visible=not departure.riding and (state.held!="" or departure.gear.held!="" or (rescue!=null and rescue.hand_wanted())))
func cancel_action()->void:
	var released_handle:=household_reach.active() and tx.active_id==0
	household_reach.stop(self)
	if released_handle:animate_hand(false,"none")
	if tx.cancel():trace.append("cancel:"+action_kind);action_kind="";hold_time=0;animate_hand(false,"sip");refresh()
func _process(dt:float)->void:
	if not is_instance_valid(player) or not is_instance_valid(hint) or departure==null:return
	if paused:
		flush_autosave()
		optional_routine.hide();vehicle_help.hide();return
	if notice_time>0:notice_time-=dt;if_done_notice()
	if subtitle_time>0:subtitle_time-=dt;if_done_subtitle()
	if pointer_block and not Input.is_action_pressed("primary"):pointer_block=false
	if tx.active_id!=0:
		if action_kind=="pour":
			if Input.is_action_pressed("primary") or "--qa" in OS.get_cmdline_user_args() or "--qa-stage02" in OS.get_cmdline_user_args() or "--qa-stage07" in OS.get_cmdline_user_args():
				var amount:=minf(dt*.84,minf(state.jug_water,1.0-state.water));state.jug_water-=amount;state.water+=amount;update_liquid()
				if state.water>=.999:
					state.water=1;state.jug_water=0;commit_action();
			else:cancel_action()
		elif action_kind=="sip":
			if Input.is_action_pressed("primary") or "--qa" in OS.get_cmdline_user_args() or "--qa-stage02" in OS.get_cmdline_user_args() or "--qa-stage07" in OS.get_cmdline_user_args():
				hold_time+=dt;if hold_time>=.65:commit_action()
			else:cancel_action()
		else:
			action_time+=dt;if action_time>=.32 and not household_reach.active():commit_action()
	flush_autosave()
	if state.brew_started and state.brew_progress<1 and state.slots.mug=="plate":
		if not brew_sound.playing:brew_sound.play()
		var advance:=dt/15.0;var prior:=state.brew_progress;state.brew_progress=minf(1.0,prior+advance);state.coffee_level=minf(1.0,state.coffee_level+state.brew_progress-prior);state.water=1-state.brew_progress
		update_liquid()
		state.coffee_temp=lerpf(state.coffee_temp,85.,clampf(dt*.3,0.,1.))
		if state.brew_progress>=1:brew_sound.stop();state.once("brew_completed");message("Кофе готов.")
	elif brew_sound.playing:brew_sound.stop()
	if state.coffee_level>.001 and not (state.brew_started and state.brew_progress<1.):state.coffee_temp=lerpf(state.coffee_temp,20.,clampf(dt*.002,0.,1.))
	if state.bed>=4 and not state.call_emitted and not state.call_pending:
		state.duty_elapsed+=dt
		if state.duty_elapsed>=DUTY_CALL_DELAY:
			state.once("dispatch_without_coffee");state.call_pending=true;call_delay=0.
	if state.call_pending and not state.call_emitted:
		call_delay+=dt
		if call_delay>.8:state.call_emitted=true;state.call_pending=false;state.once("call_started");radio_sound.play();say("Мэй: Седьмой, ответьте. Прорыв льда у озера Лун. Один человек в воде.",8.0)
	if not state.events.has("alarm_off") and not alarm_sound.playing:alarm_sound.play()
	if state.call_emitted and not state.call_ack:
		radio_repeat+=dt
		if radio_repeat>=7.0:radio_repeat=0.0;radio_sound.play()
	if player.position.y<-48 and (departure==null or not departure.riding):
		player.position=Vector3(5.2,.15,.55);player.velocity=Vector3.ZERO;message("Граница первой тестовой локации. Возвращение к посту.")
	if map_open:
		objective.text=cabin.weather.clock_text()+" • "+objective_text();optional_routine.hide();vehicle_help.hide();return
	current_target="" if departure.riding else ray_target()
	var raw_hint:="" if departure.riding else hint_text(current_target)
	if not departure.riding and state.held in ["mug","jug","spoon","paper","holder","mic"] and not raw_hint.contains("G "):raw_hint+=" · G — отпустить"
	var item_name:=str(TITLE.get(current_target,DepartureController.NAMES.get(current_target,household.label(current_target))))
	interaction_profile.apply_hud(hint,cross,raw_hint,current_target,item_name,not departure.riding)
	update_objectives_hud()
func if_done_notice()->void:
	if notice_time<=0:notice.text=""
func if_done_subtitle()->void:
	if subtitle_time<=0:subtitle.text=""
func commit_action()->void:
	if not tx.contact(action_ticket):return
	var prior_camera:=player.camera.global_transform
	var act:=action_kind;var id:String=tx.action.target
	var grab:Node3D=cabin.objects.get(id) if body.reconstructed and act in ["pick","gear_pick"] else null
	var before_grab:=grab.global_position if is_instance_valid(grab) else Vector3.ZERO
	trace.append("contact:"+act+":"+id);click_sound.position=player.global_position;click_sound.play()
	match act:
		"wake_alarm":state.bed=maxi(state.bed,1);alarm_sound.stop();state.once("alarm_off")
		"fold_blanket":state.bed=2;cabin.objects.blanket.rotation.z=-.12;cabin.objects.blanket.position.z=-.27;state.once("blanket_folded")
		"sit_bed":state.bed=3;player.eye.position=Vector3(-.54,1.11,.12);state.once("bed_sitting");player.begin_transition(prior_camera,.58)
		"stand_bed":state.bed=4;player.position=Vector3(-1.78,0,-.83);player.eye.position=Vector3(0,1.73,0);player.active=true;state.once("stood_up");player.begin_transition(prior_camera,.55)
		"toggle_cabinet":
			if not set_door_amount("cabinet",0. if door_amount("cabinet")>.5 else 1.):message("Отойдите от створки.")
		"toggle_entry":
			if not set_door_amount("entry",0. if door_amount("entry")>.5 else 1.):message("Отойдите от двери.")
		"toggle_bedside":state.zone_lights.bedside=not state.zone_lights.bedside
		"toggle_desk":state.zone_lights.desk=not state.zone_lights.desk
		"toggle_kitchen":state.zone_lights.kitchen=not state.zone_lights.kitchen
		"free_sit":seat_at(id,prior_camera)
		"free_lie":seat_at("bed_lie",prior_camera)
		"free_stand":leave_seat(prior_camera)
		"toggle_house_light":state.house_light_on=not state.house_light_on;state.once("interior_light_switched");message("Освещение включено." if state.house_light_on else "Освещение выключено.")
		"clear_dash_snow":departure.gear.dash_cleared=true;message("Приборная панель очищена.")
		"toggle_tap":state.tap_on=not state.tap_on;message("Вода открыта." if state.tap_on else "Вода закрыта.")
		"refill_jug":state.jug_water=1.;state.once("jug_refilled")
		"fill_mug_water":state.mug_water=1.;state.coffee_temp=16.;state.once("mug_filled_with_water")
		"empty_mug":state.coffee_level=0.;state.mug_water=0.
		"stop_brew":state.brew_started=false;brew_sound.stop();message("Кофеварка остановлена.")
		"clean_filter":state.brew_started=false;state.brew_progress=0.;state.filter_in=false;state.grounds_in=false;state.slots.paper="shelf";state.transforms.erase("paper");state.held="holder";state.slots.holder="hand";state.once("filter_replaced")
		"toggle_lamp":state.lamp_on=not state.lamp_on;message("Фонарь включён." if state.lamp_on else "Фонарь выключен.")
		"toggle_lid":set_door_amount("lid",0. if door_amount("lid")>.5 else 1.)
		"toggle_postcard":state.postcard_seen=true;say("На обороте: Старый спуск, западнее вехи 3.")
		"pick":state.held=id;state.slots[id]="hand"
		"place_plate":put("plate",Vector3(1.76,1.048,-1.865))
		"place_prep":put("prep",Vector3(1.42,.994,-1.91))
		"place_holder":put("brewer",initial_positions.holder)
		"place_mic":put("radio",initial_positions.mic)
		"place_surface":
			var p:Vector3=cabin.targets[id].global_position;p.y-=.055
			# Fixed small, distinct positions prevent item duplication/stack overlap.
			if state.held=="spoon":p.x-=.22
			elif state.held=="jug":p.x+=.22
			elif state.held=="paper":p.z-=.18
			put(id,p)
		"insert_filter":state.filter_in=true;state.slots.paper="inside";state.held=""
		"scoop":state.spoon_loaded=true;message("Ложка наполнена.")
		"grounds":state.spoon_loaded=false;state.grounds_in=true;message("Молотый кофе в фильтре.")
		"pour":state.once("water_ready")
		"brew":state.brew_started=true;state.once("brew_started");message("Кофеварка включена.")
		"sip":
			if state.coffee_level>.001:
				state.coffee_level=maxf(0,state.coffee_level-.13);state.sips+=1
				if state.sips==1:
					state.once("first_sip_committed")
					if not state.call_emitted and not state.call_pending:state.call_pending=true;call_delay=0
			else:state.mug_water=maxf(0.,state.mug_water-.13)
		"answer","support":commit_dispatch_radio(act)
		"show_map":set_map(true)
	if act.begins_with("house_"):
		if not cabin.household_world.can_toggle(id,household,player):message("Отойдите от дверцы или ящика.")
		else:
			var info:=household.commit(act,cabin.weather)
			if info!="":message(info)
	if act.begins_with("gear_"):departure.commit(act,id)
	if act.begins_with("rescue_"):rescue.commit(act,id)
	if act.begins_with("eve_"):evening.commit(act,id)
	if act in ["free_place","free_drop"]:free_items.commit(act,id)
	tx.finish(action_ticket);action_kind=""
	if not household_reach.active() or act=="house_eat":animate_hand(false,"sip" if act=="sip" else "none")
	refresh()
	if household_reach.active() and act!="house_eat":hand.visible=true
	if is_instance_valid(grab) and grab.get_parent()==hold and before_grab.distance_to(grab.global_position)>.012:
		# Preserve the actual old position at contact; only visual travel is blended. Ownership/state changes once in the transaction.
		pickup_node=grab;pickup_dest=grab.position;grab.global_position=before_grab
		pickup_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT);pickup_tween.tween_property(grab,"position",pickup_dest,clampf(before_grab.distance_to(hold.global_position)*.28,.14,.29));pickup_tween.tween_callback(if_done_pickup)
	if act=="support":call_deferred("request_autosave")
func commit_dispatch_radio(act:String)->void:
	if act=="answer":
		state.call_ack=true;state.once("call_acknowledged");say("Мэй: Метка скачет по бухте. Ли, скажите ещё раз, что видите.\nЛи: Дом ваш… Между ёлок. Две рядом. Я за доску держусь.",10.0)
	elif act=="support":
		state.support_requested=true;state.once("support_requested");say("Натан: Проверю старый спуск. Пришлите группу к третьей вехе.\nМэй: Уже едут. Я останусь с ним на канале.",10.0);message("Вызов принят. Подготовьте форму и снаряжение к выезду.")
func mounted_dispatch_radio()->void:
	# A chest radio is usable without leaving the driving pose or beginning a
	# hand transaction targeting the cabin. Same narrative mutations as on foot.
	if not departure.riding or departure.gear.slots.portable_radio!="worn":message("Нужна нагрудная рация.");return
	if evening.complete:message("Дежурство завершено. Новых вызовов нет.");return
	if not state.call_emitted:message("Канал дежурства пока свободен.");return
	if not state.call_ack:commit_dispatch_radio("answer")
	elif not state.map_marked:message("Остановитесь в безопасном месте, слезьте и отметьте район на карте.")
	elif not state.support_requested:commit_dispatch_radio("support");call_deferred("request_autosave")
	else:message("Мэй на связи. Группа оповещена.")
func mug_grip_offset()->Vector3:
	return Vector3(-.058,-.105,-.019) if body.reconstructed else Vector3(-.065,-.105,-.04)
func if_done_pickup()->void:
	if is_instance_valid(pickup_node) and pickup_node.get_parent()==hold:pickup_node.position=pickup_dest
	pickup_node=null
func seat_at(id:String,prior:Transform3D)->void:
	state.seated_id=id;player.active=false;player.velocity=Vector3.ZERO
	match id:
		"chair_desk":player.position=Vector3(-1.92,.02,.68);player.rotation.y=0.;player.eye.position=Vector3(-.72,1.16,-.06)
		"chair_window":player.position=Vector3(2.69,.02,.68);player.rotation.y=PI;player.eye.position=Vector3(0,1.10,-.58)
		"sit":player.position=Vector3(-1.78,.02,-.83);player.rotation.y=0.;player.eye.position=Vector3(-.54,1.11,.12)
		"bed_lie":player.position=Vector3(-1.85,.02,-1.0);player.rotation.y=0.;player.eye.position=Vector3(-1.10,.91,-.70)
	player.look_enabled=true;player.begin_transition(prior,.48);state.once("free_rest")
func leave_seat(prior:Transform3D)->void:
	state.seated_id="";player.eye.position=Vector3(0,1.73,0);player.active=true;player.begin_transition(prior,.44);selector.clear()
func put(slot:String,p:Vector3)->void:
	if state.held=="":return
	state.transforms[state.held]=[p.x,p.y,p.z];state.slots[state.held]=slot;state.held=""
func mark_map()->void:
	if not state.call_ack:message("Сначала примите вызов по рации.");return
	if not state.map_marked:state.map_marked=true;state.once("area_marked");say("Натан: Старый спуск, западнее третьей вехи.")
	set_map(true)
func refresh()->void:
	cabin.objects.cabinet.rotation.y=-1.42*door_amount("cabinet")
	cabin.objects.entry.rotation.y=-1.48*door_amount("entry")
	cabin.objects.lid.rotation.x=-1.2*door_amount("lid")
	cabin.porch.visible=state.lamp_on
	cabin.set_interior_light(state.house_light_on)
	cabin.set_zone_light(state.zone_lights)
	cabin.set_tap(state.tap_on)
	cabin.set_dash_snow(not departure.gear.dash_cleared) if departure!=null else cabin.set_dash_snow(true)
	if state.bed>=2:cabin.objects.blanket.rotation.z=-.12;cabin.objects.blanket.position.z=-.27
	else:cabin.objects.blanket.rotation.z=0;cabin.objects.blanket.position.z=-.88
	for id in state.slots:
		var obj:Node3D=cabin.objects[id];var slot:String=state.slots[id]
		if slot=="hand":
			if obj.get_parent()!=hold:obj.reparent(hold,false)
			obj.position=Vector3.ZERO;obj.rotation=Vector3.ZERO
			if id=="mug":obj.position=mug_grip_offset()
			cabin.set_target_enabled(id,false)
		else:
			if obj.get_parent()!=cabin:obj.reparent(cabin,false)
			var p:Vector3=initial_positions[id]
			if state.transforms.has(id):var a=state.transforms[id];p=Vector3(a[0],a[1],a[2])
			if id=="paper" and slot=="inside":
				var holder:Node3D=cabin.objects.holder
				if obj.get_parent()!=holder:obj.reparent(holder,false)
				obj.position=Vector3(0,.014,0);obj.rotation=Vector3.ZERO;cabin.set_target_enabled(id,false);continue
			obj.position=p;obj.rotation=Vector3.ZERO
			cabin.set_target_enabled(id,not (id=="mug" and slot=="cupboard" and not state.cabinet_open))
	# Holder socket area must never steal the holder's own pickup; prep area similar.
	cabin.set_target_enabled("holder_socket",state.held=="holder")
	cabin.set_target_enabled("prep",state.held=="holder")
	cabin.set_target_enabled("plate",state.held=="mug")
	cabin.set_target_enabled("mic_hook",state.held=="mic")
	for key in ["desk","counter","sill"]:cabin.set_target_enabled(key,state.held!="")
	cabin.set_target_enabled("sit",state.bed!=3 and state.seated_id=="");hand.visible=state.held!="" or tx.active_id!=0 or (departure!=null and departure.gear.held!="")
	if departure!=null:departure.refresh();body.update_outfit(departure.gear.slots)
	if rescue!=null:rescue.refresh()
	if evening!=null:evening.refresh()
	if free_items!=null:free_items.refresh()
	if cabin.household_world!=null:cabin.household_world.update(household,player)
	update_liquid()
func update_liquid()->void:
	cabin.cup_liquid.visible=state.coffee_level+state.mug_water>.001;cabin.cup_liquid.position.y=.018+(state.coffee_level+state.mug_water)*.071;cabin.set_mug_water(state.mug_water>.001)
	cabin.grounds_visual.visible=state.grounds_in
	cabin.spoon_visual.visible=state.spoon_loaded
	cabin.jug_water_visual.visible=state.jug_water>.005;cabin.jug_water_visual.position.y=.02+state.jug_water*.105
func hint_text(id:String)->String:
	if inspecting:return "ПКМ отпустить — закончить осмотр"
	if drag_id!="":return "Двигайте мышь — открыть/закрыть · отпустить ЛКМ"
	if tx.active_id!=0:
		if action_kind=="sip":return "Удерживайте ЛКМ — сделать глоток"
		if action_kind=="pour":return "Удерживайте ЛКМ — налить воду  %d%%"%int(state.water*100)
		return "…"
	if state.seated_id!="":return "ПРОБЕЛ   Встать"
	if state.bed==3:return "ПРОБЕЛ   Встать"
	if state.bed<4:
		if id=="alarm" and not state.events.has("alarm_off"):return "E   Выключить будильник"
		if id=="blanket" and not state.events.has("blanket_folded"):return "ЛКМ   Откинуть одеяло"
		if id=="sit":return "E   Сесть"
		if id=="bedside_switch":return "E   Лампа"
		return ""
	if evening!=null:
		var eve_hint:=evening.hint(id)
		if eve_hint!="":return eve_hint
	if rescue!=null:
		var rescue_hint:=rescue.hint(id)
		if rescue_hint!="":return rescue_hint
	if household!=null:
		var hh:=household.hint(id,state.held=="" and departure.gear.held=="")
		if hh!="":return hh
	if id=="faucet":return "E   Закрыть кран" if state.tap_on else "E   Открыть кран"
	if id=="sink" and state.held=="jug":return "ЛКМ   Наполнить кувшин" if state.tap_on else "Откройте воду"
	if id=="sink" and state.held=="mug":return "ЛКМ   Наполнить водой" if state.tap_on and state.coffee_level<.001 and state.mug_water<.99 else "ЛКМ   Вылить"
	if id=="house_switch":return "E   Выключить свет" if state.house_light_on else "E   Включить свет"
	if id in ["bedside_switch","desk_switch","kitchen_switch"]:return "E   Выключить лампу" if state.zone_lights.get(id.trim_suffix("_switch"),false) else "E   Включить лампу"
	if id in ["chair_desk","chair_window","sit"]:return "E   Сесть"
	if id=="blanket":return "E   Лечь"
	if id=="alarm" and not state.events.has("alarm_off"):return "E   Выключить будильник"
	if id=="dash_snow" and not departure.gear.dash_cleared:return "ЛКМ   Очистить приборную панель"
	if departure!=null:
		var gear_hint:=departure.hint(id)
		if gear_hint!="":return gear_hint
	if state.held=="mic":return "F   Повесить тангенту" if id=="mic_hook" else "R   Передать сообщение"
	if state.held=="mug":
		if id=="plate":return "F   Поставить под носик"
		if id in ["counter","desk","sill"]:return "F   Поставить кружку"
		if state.coffee_level+state.mug_water>.001:return "ЛКМ   Сделать глоток"
	if state.held=="holder":return "F   Поставить держатель" if id in ["prep","holder_socket"] else "Держатель фильтра в руке"
	if state.held=="spoon":
		if id=="jar":return "ЛКМ   Набрать кофе"
		if id=="holder":return "ЛКМ   Высыпать кофе"
		if id in ["counter","desk","sill"]:return "F   Положить ложку"
	if state.held=="paper" and id=="holder":return "E   Вложить фильтр"
	if state.held=="jug":
		if id=="lid":return "ЛКМ   Налить воду"
		if id in ["counter","desk","sill"]:return "F   Поставить кувшин"
	if state.held!="" and id in ["counter","desk","sill"]:return "F   Положить предмет"
	if id=="brewer":return "Кофеварка работает  %d%%"%int(state.brew_progress*100) if state.brew_started and state.brew_progress<1 else "ЛКМ   Включить кофеварку"
	if id=="lid":return "E   Закрыть бак" if state.lid_open else "E   Открыть бак"
	if id in ["cabinet","entry"]:return "E   "+("Закрыть" if (state.cabinet_open if id=="cabinet" else state.entry_open) else "Открыть")
	if id=="lamp":return "E   Проверить фонарь"
	if id=="map":return "E   Развернуть карту"
	if id=="postcard":return "E   Перевернуть открытку"
	if state.slots.has(id) and state.held=="":return "E   Взять · "+str(TITLE.get(id,id))
	return free_items.hint(id) if free_items!=null and state.held!="" else ""
func objective_text()->String:
	return Objectives.mission_text(self)
func update_objectives_hud()->void:
	var capture:bool="--capture" in OS.get_cmdline_user_args()
	objective.text="" if capture else cabin.weather.clock_text()+" • "+objective_text()
	var routine:=Objectives.routine_text(self)
	optional_routine.visible=not capture and interaction_profile.show_hints and routine!=""
	optional_routine.text="По желанию · Кофе: "+routine if optional_routine.visible else ""
	vehicle_help.visible=not capture and departure.riding
	if vehicle_help.visible:
		vehicle_help.text=Objectives.vehicle_status(self)+( "\n"+departure.hint("") if interaction_profile.show_hints else "")
	else:vehicle_help.text=""
func request_autosave()->void:
	if shutting_down:return
	autosave_pending=true
	flush_autosave()
func flush_autosave()->void:
	if autosave_pending and tx.active_id==0:save_game()
func save_game()->void:
	# Explicit F5 retains its original cancel-before-contact semantics. Automatic
	# checkpoints reach here only when the transaction is idle (or on exit).
	autosave_pending=false
	if tx.active_id!=0:cancel_action()
	var free_snapshot:Dictionary=free_items.snapshot() if free_items!=null else {}
	var p:=player.position;var data={"terrain_revision":Saves.TERRAIN_REVISION,"state":state.snapshot(),"player":[p.x,p.y,p.z],"yaw":player.rotation.y,"pitch":player.eye.rotation.x,"stance":player.stance_height,"kneeling":player.kneeling,"headlamp":headlamp.mode,"departure":departure.snapshot(),"rescue":rescue.snapshot() if rescue!=null else {},"evening":evening.snapshot() if evening!=null else {},"weather":cabin.weather.snapshot_timing(),"footprints":cabin.footprints.snapshot(),"free_items":free_snapshot,"household":household.snapshot()}
	message("Сохранено." if Saves.save(data,save_path) else "Не удалось сохранить.")
func restore_game()->void:
	autosave_pending=false
	household_reach.stop(self)
	if tx.active_id!=0:cancel_action()
	var data:=Saves.load_data(save_path)
	if not data.is_empty():Saves.migrate_terrain(data,cabin.surface)
	var candidate:=State.new()
	if not data.get("state") is Dictionary or not data.get("player") is Array or not candidate.restore(data.state):message("Совместимое сохранение не найдено.");return
	var home_candidate:=Household.new()
	if not home_candidate.restore(data.get("household",{})):message("Состояние дома повреждено.");return
	var p:Array=data.player
	if p.size()!=3:message("Повреждённое сохранение.");return
	for component in p:
		if not (component is float or component is int) or not is_finite(float(component)) or absf(float(component))>1500:message("Повреждённые координаты.");return
	selector.clear();player.reset_view();state=candidate;player.position=Vector3(p[0],p[1],p[2]);player.rotation.y=float(data.get("yaw",0));player.eye.rotation.x=float(data.get("pitch",0));player.eye.position=Vector3(0,1.73,0) if state.bed==4 else Vector3(-1.1,.91,-.7)
	if state.bed==3:player.eye.position=Vector3(-.54,1.11,.12)
	if not departure.restore(data.get("departure",{})):message("Состояние снаряжения не восстановлено.");return
	if rescue!=null and not rescue.restore(data.get("rescue",{})):message("Состояние спасения повреждено.");return
	if evening!=null and not evening.restore(data.get("evening",{})):message("Вечернее состояние повреждено.");return
	# Old 0.5/0.6 tour saves could return without a rescue: retain equipment and tracks
	# while reopening the lake trip instead of pretending the rescue was completed.
	cabin.footprints.restore(data.get("footprints",{}))
	if free_items!=null and not free_items.restore(data.get("free_items",{})):message("Повреждено сохранение свободных предметов.");return
	var legacy_tour:=departure.gear.returned and not rescue.can_return() and not legacy_route_test()
	if legacy_tour:
		departure.gear.returned=false;departure.gear.arrived=false
		evening.restore({})

	headlamp.set_mounted(departure.gear.slots.get("helmet","")=="worn");headlamp.set_mode(int(data.get("headlamp",0)));cabin.weather.restore_timing(data.get("weather",{}),cabin.weather.phase_for(state,departure.gear,departure.riding))
	household=home_candidate;cabin.household_world.update(household,player,true)
	player.active=state.bed==4 and state.seated_id=="" and not paused and not departure.riding;player.reset_view();var h=data.get("stance",player.STAND_HEIGHT);player.restore_stance(float(h) if (h is float or h is int) and is_finite(float(h)) else player.STAND_HEIGHT,bool(data.get("kneeling",false)));refresh();if state.events.has("alarm_off"):alarm_sound.stop()
	if state.seated_id!="":seat_at(state.seated_id,player.camera.global_transform)
	message("Сохранение загружено. Старый маршрут сохранён; теперь доступен выезд за Ли." if legacy_tour else "Сохранение загружено.")
# QA uses the same actions/transactions as the player. Camera placements are test-only.
var qa_checks:=0
var qa_fails:=0
func check(ok:bool,label:String)->void:
	qa_checks+=1
	if ok:print("PASS ",label)
	else:qa_fails+=1;push_error("FAIL "+label)
func wait_idle()->void:
	var deadline:=Time.get_ticks_msec()+20000
	# QA waits for real contact/pose completion, not just the gameplay transaction.
	while (tx.active_id!=0 or household_reach.active() or (pickup_tween!=null and pickup_tween.is_running()) or player.transition_remaining>0. or (departure!=null and (departure.mount_remaining>0. or departure.exit_remaining>0. or departure.stop_request!=0 or departure.worn_pose.active or departure.bare_pose.active or departure.left_worn_pose.active or departure.left_bare_pose.active))) and Time.get_ticks_msec()<deadline:await get_tree().process_frame
func qa_at(id:String,kind:String,expected:String="")->bool:
	if not cabin.targets.has(id):return false
	var t:Node3D=cabin.targets[id]
	if state.bed==4 and (departure.gear.slots.has(id) or id in ["mount","mount_right","cargo_rack","strap_left","strap_right","gear_bench","dash_snow"] or absf(t.global_position.z)>3.5):
		var pos:=t.global_position
		var candidates:Array[Vector3]=[]
		if id in ["mount","mount_right","cargo_rack","strap_left","strap_right"] or absf(pos.x)>8. or absf(pos.z)>3.5:
			for a in [0.,PI/2,PI,PI*1.5]:var q:=pos+Vector3(cos(a)*.95,0,sin(a)*.95);q.y=cabin.surface.height_at(q.x,q.z)+.05;candidates.append(q)
		else:
			for delta in [Vector3(-.75,0,0),Vector3(-.65,0,.40),Vector3(-.65,0,-.40),Vector3(0,0,.72),Vector3(0,0,-.72)]:candidates.append(Vector3(clampf(pos.x+delta.x,-3.68,3.68),0,clampf(pos.z+delta.z,-1.34,2.0)))
		for q in candidates:
			player.position=q;player.eye.position=Vector3(0,1.30 if pos.y<.8 else 1.52,0);player.aim_at(t.global_position)
			await get_tree().physics_frame;player.aim_at(t.global_position)
			if ray_target()==id:break
	elif state.bed==4:
		var pos:=t.global_position
		# Approach from the occupied side of the counter, desk or bedside.
		var z:=pos.z+.76 if pos.z<-.4 else pos.z-.75
		player.position=Vector3(clampf(pos.x,-3.65,3.65),0,z)
		if id=="entry" and not state.entry_open:player.position=Vector3(2.82,0,.91) # approach outside the swept doorway
		if id=="cabinet":player.position=Vector3(cabin.objects.cabinet.global_position.x-.52,0,cabin.objects.cabinet.global_position.z+.64) # approach from clear hinge side, outside the real swing
		player.eye.position=Vector3(0,1.55,0)
	player.aim_at(t.global_position)
	await get_tree().physics_frame;await get_tree().physics_frame
	player.aim_at(t.global_position)
	var found:=ray_target();check(found==id,"camera ray "+id+" got "+found+" eye="+str(player.camera.global_position)+" target="+str(t.global_position))
	if found!=id:return false
	var before:=trace.size();var e:=InputEventAction.new();e.action=kind;e.pressed=true;_input(e)
	await wait_idle()
	var ok:=trace.size()>before and (expected=="" or trace.slice(before).any(func(s):return str(s).begins_with("contact:"+expected+":")))
	check(ok,kind+" "+id+" commits "+expected);return ok
func qa_direct(kind:String,id:String,expect:bool=true)->void:
	var ok:=perform(kind,id);check(ok==expect,kind+" "+id+" gate "+str(expect));await wait_idle()
func qa()->void:
	# Deterministic isolated save path, no personal saved game modification.
	await get_tree().physics_frame
	check(state.bed==0,"starts in bed");check(not player.active,"walking locked until standing")
	await qa_at("alarm","interact","wake_alarm")
	await qa_at("blanket","primary","fold_blanket")
	await qa_at("sit","interact","sit_bed")
	await qa_direct("stand","");check(state.bed==4 and player.active,"standing unlocks movement")
	if "--qa-stage07" in OS.get_cmdline_user_args():
		await qa_at("house_switch","interact","toggle_house_light");check(state.house_light_on,"interactive cabin lighting")
	check(not perform("primary","brewer"),"cannot brew empty")
	check(not perform("interact","mug"),"closed cabinet blocks cup pickup")
	check(perform("interact","cabinet"),"begin cabinet transaction");cancel_action();check(not state.cabinet_open and tx.active_id==0,"cancel before contact preserves closed cabinet")
	# Test actual physics movement on floor.
	player.position=Vector3(-.2,.03,.1);player.rotation.y=0;Input.action_press("forward")
	for i in range(48):await get_tree().physics_frame
	Input.action_release("forward");check(player.position.z<-.72 and player.position.z> -1.25,"WASD at new 1.5 m/s walking speed")
	await qa_at("cabinet","interact","toggle_cabinet");check(state.cabinet_open,"cabinet open")
	await qa_at("mug","interact","pick");check(state.held=="mug","cup unique hold")
	save_game();state=State.new();restore_game();check(state.held=="mug" and cabin.objects.mug.get_parent()==hold,"save during held cup has no duplicate")
	await qa_at("plate","place","place_plate");check(state.slots.mug=="plate","cup under spout")
	await qa_at("holder","interact","pick")
	await qa_at("prep","place","place_prep")
	await qa_at("paper","interact","pick")
	await qa_at("holder","interact","insert_filter");check(state.filter_in,"paper installed")
	await qa_at("spoon","interact","pick");await qa_at("jar","primary","scoop");await qa_at("holder","primary","grounds");check(state.grounds_in and not state.spoon_loaded,"grounds transferred once")
	check(not perform("primary","holder"),"empty spoon cannot duplicate grounds")
	await qa_at("counter","place","place_surface")
	await qa_at("holder","interact","pick");await qa_at("holder_socket","place","place_holder")
	await qa_at("lid","interact","toggle_lid");check(state.lid_open,"lid opened")
	await qa_at("jug","interact","pick");check(perform("primary","lid"),"begin pouring")
	for i in range(20):await get_tree().process_frame
	cancel_action();check(state.water>0 and state.water<.99 and is_equal_approx(state.water+state.jug_water,1),"pour interruption preserves amount")
	await qa_at("lid","primary","pour");check(state.water>=.99 and state.jug_water==0,"water conserved")
	await qa_at("counter","place","place_surface");await qa_at("lid","interact","toggle_lid")
	await qa_at("brewer","primary","brew");check(state.brew_started,"brew started")
	for i in range(60):await get_tree().process_frame
	await qa_at("mug","interact","pick");var progress:=state.brew_progress
	for i in range(40):await get_tree().process_frame
	check(is_equal_approx(progress,state.brew_progress),"brew pauses with cup removed")
	await qa_at("plate","place","place_plate")
	# Actual 15-second logical brew, fixed visual step in headless mode.
	var deadline:=Time.get_ticks_msec()+90000
	var brew_frames:=0
	while state.brew_progress<1 and Time.get_ticks_msec()<deadline and brew_frames<1200:
		brew_frames+=1;await get_tree().process_frame
	check(state.brew_progress>=1 and state.coffee_level>.99,"brew completed")
	await qa_at("mug","interact","pick");
	if "--qa-stage05" in OS.get_cmdline_user_args():
		var prior_path:=save_path;save_path="user://stage05_coffee_qa.json";save_game();save_path=prior_path
	var prev_level:=state.coffee_level;check(perform("primary",""),"begin sip");cancel_action();check(state.sips==0 and state.coffee_level==prev_level,"cancel sip before contact preserves level")
	await qa_direct("primary","");check(state.sips==1,"drink committed once")
	for i in range(75):await get_tree().process_frame
	check(state.call_emitted and state.events.count("first_sip_committed")==1,"first sip triggers dispatch once")
	await qa_at("desk","place","place_surface");await qa_at("mic","interact","pick");await qa_direct("radio","");check(state.call_ack,"answered dispatch")
	await qa_at("mic_hook","place","place_mic");await qa_at("map","interact","show_map");check(map_open,"map opened")
	mark_map();set_map(false);check(state.map_marked,"marked old descent")
	await qa_at("mic","interact","pick");await qa_direct("radio","");check(state.support_requested,"support requested")
	await qa_at("mic_hook","place","place_mic");var record:=state.snapshot();save_game();state=State.new();restore_game();check(state.support_requested and state.sips==record.sips and state.slots==record.slots,"save restored unique items and story")
	check(state.events.count("first_sip_committed")==1,"one-shot event persists")
	var bad:=state.snapshot();bad["held"]="mug";check(not State.new().restore(bad),"reject inconsistent saved item ownership")
	print("OUTPOST_MORNING_QA ",qa_checks-qa_fails,"/",qa_checks," events=",JSON.stringify(state.events)," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," static_memory=",Performance.get_monitor(Performance.MEMORY_STATIC))
	if "--qa-stage03" in OS.get_cmdline_user_args():await qa_stage03()
	if "--qa-stage04" in OS.get_cmdline_user_args():qa_stage04()
	if "--qa-stage02" in OS.get_cmdline_user_args() or "--qa-stage07" in OS.get_cmdline_user_args():await qa_stage02()
	if "--qa-stage05" in OS.get_cmdline_user_args():await qa_stage05()
	await shutdown(qa_fails)
func shutdown(code:int=0)->void:
	if shutting_down:return
	# A completed world milestone must not be lost if the player exits during
	# the deferred action; close now has the same safe cancellation as F5.
	if autosave_pending:save_game()
	shutting_down=true
	player.active=false;body.stop_walking_ik()
	cabin_wind.stop()
	if rescue!=null:rescue.stop_audio()
	foot_mix.stop()
	for a in [alarm_sound,radio_sound,brew_sound,click_sound,cabin.sled.audio]:
		if is_instance_valid(a):a.stop();a.stream=null
	var deadline:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<deadline:await get_tree().process_frame
	get_tree().quit(code)
func capture()->void:
	# Actual Godot camera captures; staged test only, never normal gameplay.
	await get_tree().process_frame;state.bed=4;player.active=false;alarm_sound.stop();player.eye.position=Vector3(0,1.73,0);refresh()
	var out:="user://captures";DirAccess.make_dir_recursive_absolute(out)
	for config in [["cabin_kitchen",Vector3(-.7,0,.7),Vector3(1.7,1.24,-1.92)],["cabin_window",Vector3(-1.7,0,-.55),Vector3(.1,1.7,2.4)],["cabin_exterior",Vector3(7.5,-.54,11.8),Vector3(0,1.7,.0)],["nr700_stationary",Vector3(12.5,-.35,10.5),Vector3(10,.12,7)]]:
		player.position=config[1];player.aim_at(config[2]);hint.text="";objective.text="";cross.hide();await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		var im:=get_viewport().get_texture().get_image();if im!=null:im.save_png(out+"/"+config[0]+".png");print("CAPTURE_OK ",config[0]," ",im.get_size())
	# From the actual QA save; use the same pickup transaction to show the held mug.
	save_path="user://outpost7_qa.json"
	restore_game();player.active=false;player.position=Vector3(-2.37,0,.49);player.eye.position=Vector3(0,1.73,0);player.aim_at(cabin.targets.mug.global_position)
	await get_tree().physics_frame;player.aim_at(cabin.targets.mug.global_position)
	if ray_target()=="mug" and perform("interact","mug"):
		await wait_idle()
		player.position=Vector3(-.75,0,.45);player.eye.position=Vector3(0,1.73,0);player.aim_at(Vector3(0,1.57,2.4));notice.text="";subtitle.text="";cross.hide()
		await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out+"/coffee_after_call.png");print("CAPTURE_OK coffee_after_call actual_saved_state=",state.sips)
	await shutdown(0)
func benchmark_preview()->void:
	if DisplayServer.get_name().to_lower()=="headless":push_error("Graphics benchmark requires a real rendering display");await shutdown(2);return
	state.bed=4;player.active=false;player.eye.position=Vector3(0,1.73,0);alarm_sound.stop();refresh();overlay.hide();Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);player.camera.keep_aspect=Camera3D.KEEP_HEIGHT;player.camera.fov=55. # matched v0.2 projection for benchmark only
	var results:Array=[];var raw:Array=[]
	var sample_count:=120;var warm_count:=24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bench-frames="):sample_count=clampi(int(arg.trim_prefix("--bench-frames=")),12,1200)
		if arg.begins_with("--warmup-frames="):warm_count=clampi(int(arg.trim_prefix("--warmup-frames=")),2,120)
	for config in [["cabin",Vector3(-.7,0,.7),Vector3(1.7,1.24,-1.92)],["window",Vector3(-1.7,0,-.55),Vector3(.1,1.7,2.4)],["exterior",Vector3(7.5,-.54,11.8),Vector3(0,1.7,0)]]:
		player.position=config[1];player.eye.position=Vector3(0,1.73,0);player.aim_at(config[2])
		for i in range(warm_count):await RenderingServer.frame_post_draw
		var durations:Array[float]=[];var prev:=Time.get_ticks_usec()
		for frame in range(sample_count):
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec();var ms:=(now-prev)/1000.;prev=now;durations.append(ms);raw.append({"scene":config[0],"frame":frame,"wall_ms":ms})
		durations.sort();var total:=0.0;var over:=0
		for ms in durations:total+=ms;if ms>50:over+=1
		var one_low:Variant=null
		if sample_count>=100:
			var slow_count:=maxi(1,int(ceil(sample_count*.01)));var slow_sum:=0.;for j in range(sample_count-slow_count,sample_count):slow_sum+=durations[j]
			one_low=1000.*slow_count/slow_sum
		results.append({"scene":config[0],"samples":sample_count,"one_percent_low_fps":one_low,"average_fps":float(sample_count)*1000./total,"p50_ms":durations[int(ceil(sample_count*.5))-1],"p95_ms":durations[int(ceil(sample_count*.95))-1] if sample_count>=20 else null,"p99_ms":durations[int(ceil(sample_count*.99))-1] if sample_count>=100 else null,"max_ms":durations.back(),"frames_over50_ms":over,"draw_calls_end":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives_end":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"engine_static_B":Performance.get_monitor(Performance.MEMORY_STATIC)})
	var report:={"scope":"Staged fixed viewpoints, real render wall timing, not complete gameplay or hardware-independent estimate","godot":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"rendering_driver":RenderingServer.get_current_rendering_driver_name(),"forest_detail_high":cabin.detail_high,"profile":cabin.visual_profile.index,"graphics":cabin.visual_profile.values.duplicate(),"adapter":RenderingServer.get_video_adapter_name(),"viewport":[get_viewport().size.x,get_viewport().size.y],"scenes":results,"frames":raw,"system_ram":OS.get_memory_info()}
	var path:="user://benchmark_preview.json"
	for arg in OS.get_cmdline_user_args():if arg.begins_with("--bench-output="):path=arg.trim_prefix("--bench-output=")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:push_error("Benchmark path unwritable: "+path);await shutdown(3);return
	f.store_string(JSON.stringify(report,"\t"));f.close();print("PREVIEW_BENCH_COMPLETE ",path, " ",JSON.stringify(results));await shutdown(0)

func _physics_process(dt:float)->void:
	if shutting_down:return
	if departure!=null:departure.physics_tick(dt)
	if foot_mix.voices.is_empty() or paused:return
	if rescue!=null:rescue.tick(dt)
	if evening!=null:evening.tick(dt)
	if free_items!=null:free_items.tick(dt)
	var weather_camera:Camera3D=cabin.sled.ride_camera if departure.riding else player.camera
	var is_inside:=not departure.riding and absf(player.position.x)<4.2 and absf(player.position.z)<2.4
	var lamp_parent:Node3D=cabin.sled.driver_lamp_anchor if departure.riding and (departure.third_person or departure.exit_remaining>0. or departure.view_remaining>0.) else weather_camera
	if headlamp.get_parent()!=lamp_parent:headlamp.reparent(lamp_parent,false);headlamp.position=Vector3.ZERO;headlamp.rotation=Vector3.ZERO
	headlamp.set_mounted(departure.gear.slots.get("helmet","")=="worn");headlamp.apply_quality(cabin.visual_profile.index)
	cabin.weather.tick(dt,state,departure.gear,departure.riding,weather_camera,is_inside)
	household.tick(dt,func(id:String,a:float,b:float)->bool:return cabin.household_world.motion_allowed(id,a,b,player))
	cabin.household_world.update(household,player);cabin.household_world.update_displays(household,cabin.weather,dt)
	departure.gear.tick_clothing(dt,not is_inside,cabin.weather.snowfall,rescue!=null and rescue.active() and rescue.stage==rescue.PULL,household.drying_multiplier())
	body.weather_tick(dt,departure.gear.snow_cover,departure.gear.wetness,departure.gear)
	cabin.footprints.tick(dt,cabin.weather.snowfall);cabin.tracks.tick(dt,cabin.weather.snowfall)
	if not departure.riding and not player.qa_no_camera_effects and hand.visible and drag_id=="":
		var from:=player.camera.global_position
		var local_end:=hand.position+Vector3(0,0,-.12)
		var to:=player.camera.to_global(local_end);var dir:=(to-from).normalized()
		var q:=PhysicsRayQueryParameters3D.create(from,to,1,[player.get_rid()]);var hit:=get_world_3d().direct_space_state.intersect_ray(q)
		var correction:=Vector3.ZERO
		if not hit.is_empty():correction=(player.camera.to_local(hit.position-dir*.05)-local_end).limit_length(.38)
		if inspecting:correction.z+=.20
		hand_clearance.position=hand_clearance.position.lerp(correction,1.-exp(-18.*dt))
	elif not departure.riding:hand_clearance.position=Vector3.ZERO
	track_drag_hand(dt)
	household_reach.tick(self,dt)
	player.carry_factor=.88 if state.held=="jug" or departure.gear.held=="bag" else 1.
	surface_check_timer+=dt
	if surface_check_timer>=.2:
		surface_check_timer=0.;player.surface_factor=1. if absf(player.position.x)<4.4 and absf(player.position.z)<2.5 else lerpf(.76,1.,cabin.surface.grip_at(player.position))
	if departure.riding:
		if body.get_parent()!=cabin.sled:body.reparent(cabin.sled,false)
		departure.animate_rider(body)
		body.set_rider_head_visible(departure.rider_head_clear(body))
		body.face_tick(dt,clampf(cabin.weather.wind_strength,0.,1.),clampf(cabin.sled.speed_ms/15.,0.,1.))
		if is_instance_valid(headlamp.model):headlamp.model.visible=headlamp.mounted and body.rider_head_visible
	else:
		body.set_rider_head_visible(false)
		if is_instance_valid(headlamp.model):headlamp.model.visible=false
		if body.get_parent()!=player:body.reparent(player,false);body.position=Vector3(0,0,.04);body.rotation=Vector3.ZERO
		body.display_body=state.bed==4 and state.seated_id!="bed_lie"
		if state.seated_id!="" and state.seated_id!="bed_lie":body.animate_seated(true)
		else:body.animate_pose(dt,player,hand.visible,is_instance_valid(left_hand) and left_hand.visible)
	cabin_wind.update(dt,is_inside,door_amount("entry"),cabin.weather.wind_strength,cabin.sled.speed_ms if departure.riding else 0.)
	if departure.riding:return
	for contact in body.locomotion.take_events():
		apply_foot_contact(contact)

func apply_foot_contact(contact:Dictionary)->void:
	foot_mix.plant(contact,body.locomotion.speed,player.crouched)
	if contact.get("surface",&"") == &"snow":
		cabin.footprints.step(contact.position,contact.normal,contact.forward,int(contact.side))

func send_action(name:String,on:bool=true)->void:
	var e:=InputEventAction.new();e.action=name;e.pressed=on;_input(e)
func qa_drive_to(goal_progress:float,max_ticks:int=18000)->Dictionary:
	var sled:=cabin.sled;departure.qa_override=true
	var max_speed:=0.;var max_off:=0.;var min_up:=1.;var traveled:=0.;var previous:=sled.global_position;var closest:=0.;var idle_ticks:=0
	var initial:float=cabin.surface.nearest(sled.global_position).progress;var direction_sign:float=-1. if goal_progress<initial else 1.
	for tick in range(max_ticks):
		var nearest:Dictionary=cabin.surface.nearest(sled.global_position);var progress:float=nearest.progress
		closest=maxf(closest,progress);var remaining:=(goal_progress-progress)*direction_sign;var dist:float=nearest.distance
		max_off=maxf(max_off,dist);max_speed=maxf(max_speed,sled.speed_ms);min_up=minf(min_up,sled.global_basis.y.dot(Vector3.UP));traveled+=sled.global_position.distance_to(previous);previous=sled.global_position
		if remaining<1.6 and dist<6:
			sled.set_commands(0,1,0)
			if sled.speed_ms<.42:return {"ok":true,"ticks":tick,"progress":progress,"max_speed":max_speed,"max_off":max_off,"min_up":min_up,"distance":traveled}
		else:
			var lookahead:=clampf(7.5+sled.speed_ms*.9,8,18);var target_progress:=minf(goal_progress,progress+lookahead) if direction_sign>0 else maxf(goal_progress,progress-lookahead);var target:=cabin.surface.position_at(target_progress);var direction:=(target-sled.global_position).slide(Vector3.UP).normalized();var front:=sled.global_basis.z.slide(Vector3.UP).normalized();var error:=atan2(front.cross(direction).dot(Vector3.UP),front.dot(direction));var steer:=clampf(error*1.35,-1,1)
			var wanted:=clampf(10.2-absf(error)*6.,2.6,10.2)
			if dist>5:wanted=minf(wanted,4.0)
			if remaining<30:wanted=minf(wanted,maxf(1.0,remaining*.28))
			var diff:=wanted-sled.forward_speed;sled.set_commands(clampf(diff*.65,0.,1.0),clampf(-diff*.4,0.,1.0),steer)
		if sled.speed_ms<.35 and remaining>20:idle_ticks+=1
		else:idle_ticks=0
		if tick%1200==0:print("ROUTE_PROGRESS tick=",tick," progress=",snappedf(progress,.1)," xz=",Vector2(sled.position.x,sled.position.z)," speed=",sled.speed_ms," off=",dist," up=",min_up)
		if idle_ticks>420 or min_up<.35 or dist>55 or not is_finite(sled.global_position.y):break
		await get_tree().physics_frame
	sled.set_commands(0,1,0);return {"ok":false,"progress":closest,"max_speed":max_speed,"max_off":max_off,"min_up":min_up,"distance":traveled}
func qa_stage02()->void:
	var prior_checks:=qa_checks;var prior_fails:=qa_fails
	check(not perform("place","mount"),"departure requires actual gear")
	for id in OutpostEquipment.WEAR:
		await qa_at(id,"interact","gear_pick")
		if departure.gear.held!=id:check(false,"picked gear "+id);continue
		await qa_direct("primary","");await qa_direct("interact","");check(departure.gear.slots[id]=="worn" and departure.gear.secured.get(id,false),"wear and secure "+id)
	check(departure.gear.dressed(),"all mandatory wearable layers secured")
	await qa_at("bag","interact","gear_bag_open");check(departure.gear.bag_open,"bag opened")
	for id in OutpostEquipment.PACK:
		await qa_at(id,"interact","gear_pick");await qa_at("bag","place","gear_pack");check(departure.gear.slots[id]=="bag","packed "+id)
	check(departure.gear.packed(),"all three separate items")
	await qa_at("bag","interact","gear_bag_close");await qa_at("bag","interact","gear_pick")
	await qa_at("cargo_rack","place","gear_load");check(departure.gear.slots.bag=="rack_vehicle","bag mounted once")
	await qa_at("strap_left","primary","gear_strap_left");await qa_at("strap_right","primary","gear_strap_right");check(departure.gear.ready_to_ride(),"real departure prerequisites satisfied")
	if not departure.gear.ready_to_ride():print("OUTPOST_STAGE02_QA ",qa_checks-prior_checks-(qa_fails-prior_fails),"/",qa_checks-prior_checks);return
	save_path="user://outpost7_ready_qa.json";save_game();var old=departure.gear.snapshot();restore_game();check(departure.gear.ready_to_ride() and departure.gear.slots==old.slots,"gear state and mounted bag save/restore")
	if "--qa-stage05" in OS.get_cmdline_user_args():
		var prior_path:=save_path;save_path="user://stage05_predeparture.json";save_game();save_path=prior_path
	if "--qa-stage07" in OS.get_cmdline_user_args():
		await qa_at("dash_snow","primary","clear_dash_snow");check(departure.gear.dash_cleared,"instrument cleared before departure")
	# Preserve the explicitly named predeparture evidence. Subsequent route
	# autosaves must not overwrite it; production save paths are unchanged.
	save_path="user://outpost7_departure_work_qa.json"
	await qa_at("mount","place","gear_mount");check(departure.riding and cabin.sled.ride_camera.current and not player.active,"first-person mount and input context")
	if not departure.riding:return
	send_action("interact");send_action("ignition");send_action("primary")
	for i in range(60):await get_tree().physics_frame
	send_action("primary",false);check(cabin.sled.engine_on and cabin.sled.tether and cabin.sled.ignition,"actual rider start sequence")
	send_action("lights");check(cabin.sled.headlamp_on,"working vehicle lamp");send_action("stand");check(not cabin.sled.parking,"parking brake released")
	var route:=await qa_drive_to(cabin.surface.length-53.)
	print("OUTPOST_ROUTE_RESULT ",JSON.stringify(route)," stamps=",cabin.tracks.samples.size()," length=",cabin.surface.length)
	check(route.ok,"actual drive to lake parking area");check(float(route.progress)>1000.,"more than 1 km actual route progress");check(float(route.max_speed)<14.,"no overspeed runaway");check(float(route.min_up)>.65,"vehicle stays upright");check(float(route.max_off)<18.,"road-following bounded")
	for i in range(60):await get_tree().physics_frame
	check(cabin.tracks.samples.size()>100,"persistent ski and track imprints")
	if route.ok:
		send_action("stand");send_action("ignition");send_action("interact");send_action("place");await wait_idle();check(not departure.riding and departure.gear.arrived,"park dismount at lake and state advances")
		save_path="user://outpost7_lake_qa.json";save_game();var count:=cabin.tracks.samples.size();restore_game();check(departure.gear.arrived and cabin.tracks.samples.size()==count,"lake and tracks survive save/load")
		save_path="user://outpost7_rescue_work_qa.json"
	if route.ok and "--qa-stage07" in OS.get_cmdline_user_args():
		check(resolve("place","mount")=="gear_mount" and not rescue.can_return(),"free travel permitted without marking rescue complete")
		await preload("res://tests/rescue_route_qa.gd").run(self)
	if route.ok and ("--qa-roundtrip" in OS.get_cmdline_user_args() or "--qa-stage07" in OS.get_cmdline_user_args()):
		# Same mounted state, no teleport: turn and drive back along the actual road.
		await qa_at("mount","place","gear_mount");check(departure.riding,"remount at lake")
		send_action("interact");send_action("ignition");send_action("primary")
		for i in range(60):await get_tree().physics_frame
		send_action("primary",false);send_action("stand")
		var back:=await qa_drive_to(4.)
		print("OUTPOST_RETURN_RESULT ",JSON.stringify(back)," stamps=",cabin.tracks.samples.size())
		check(back.ok and float(back.progress)<12.,"actual return to post");check(float(back.distance)>1000.,"return physical distance")
		if back.ok:
			for i in range(60):await get_tree().physics_frame
			send_action("stand");send_action("ignition");send_action("interact");send_action("place");await wait_idle();check(departure.gear.returned and not departure.riding,"park and dismount back at post")
			save_path="user://outpost7_return_qa.json";save_game();var num:=cabin.tracks.samples.size();restore_game();check(departure.gear.returned and cabin.tracks.samples.size()==num,"return and track state recover")
			if "--qa-stage07" in OS.get_cmdline_user_args():await evening.qa_run(self)
	print("OUTPOST_STAGE02_QA ",qa_checks-prior_checks-(qa_fails-prior_fails),"/",qa_checks-prior_checks," route=",route.ok)
	if "--qa-stage07" in OS.get_cmdline_user_args():
		check(rescue.can_return() and evening.complete and departure.gear.returned,"complete first day after rescue, return and journal");print("OUTPOST_STAGE07_COMPLETE ",qa_checks-qa_fails,"/",qa_checks," rescue=",rescue.stage," evening=",evening.complete)
func capture_stage02()->void:
	# Capture staged actual exported QA checkpoints, no fabricated vehicle movement.
	await get_tree().physics_frame;save_path="user://outpost7_ready_qa.json";restore_game();var out:="user://captures02";DirAccess.make_dir_recursive_absolute(out)
	if departure.gear.ready_to_ride():
		var t:Node3D=cabin.targets.mount;var p:=t.global_position;player.position=Vector3(p.x-.85,cabin.surface.height_at(p.x-.85,p.z),p.z);player.eye.position=Vector3(0,1.73,0);player.aim_at(t.global_position);await get_tree().physics_frame
		if resolve("place","mount")=="gear_mount":perform("place","mount");await wait_idle()
		if departure.riding:
			await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png(out+"/driver_view.png");print("CAPTURE02 driver_view")
	# Load actual successful lake checkpoint produced by road QA.
	save_path="user://outpost7_lake_qa.json";restore_game();await get_tree().physics_frame
	if departure.gear.arrived:
		player.active=false;player.position=cabin.sled.position+Vector3(-4,0,-2);player.position.y=cabin.surface.height_at(player.position.x,player.position.z)+.03;player.eye.position=Vector3(0,1.73,0);player.aim_at(cabin.sled.global_position+Vector3(0,.3,1));await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png(out+"/lake_parked.png");print("CAPTURE02 lake_parked")
	await shutdown(0)

func capture_stage03()->void:
	# Use a real successful save from automated gameplay, then aim actual first-person camera.
	await get_tree().physics_frame
	var out:="user://captures03";DirAccess.make_dir_recursive_absolute(out)
	save_path="user://outpost7_ready_qa.json";restore_game()
	player.active=false;player.position=Vector3(8.35,cabin.surface.height_at(8.35,6.1)+.08,6.1);player.eye.position=Vector3(0,1.735,-.16);player.rotation.y=0.;player.eye.rotation.x=-1.42;player.eye.rotation.y=0.;body.display_body=true;body.animate_pose(.016,player,false)
	notice.text="";subtitle.text="";hint.text="";cross.hide()
	await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/body_winter.png");print("CAPTURE03 body_winter")
	# Screenshot of real options, not a mockup.
	set_pause(true);open_control_settings();await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/controls.png");print("CAPTURE03 controls")
	set_pause(false);save_path="user://outpost7_ready_qa.json";restore_game();for i in range(90):await get_tree().physics_frame
	await qa_at("mount","place","gear_mount");await wait_idle()
	if departure.riding:
		cabin.sled.ride_camera.rotation.x=-.83;notice.text="";hint.text="";subtitle.text="";cross.hide();await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png(out+"/driver_body.png");print("CAPTURE03 driver_body")
	await shutdown(0)

func qa_stage03()->void:
	var before:=qa_checks;var prior_fails:=qa_fails
	check(body.skeleton!=null and body.skeleton.get_bone_count()>=16,"actual imported first-person skeleton")
	check(body.groups.size()>=20,"separate body / apparel meshes")
	check(player.camera.keep_aspect==Camera3D.KEEP_WIDTH and absf(player.camera.fov-88.)<.1,"horizontal 88 degree FOV")
	await qa_at("mug","interact","pick")
	var held_before:=state.held
	start_inspect();var motion:=InputEventMouseMotion.new();motion.screen_relative=Vector2(70,20);_input(motion)
	check(inspecting and absf(hold.rotation.y)>.2 and not player.look_enabled,"inspect actual held 3D object")
	var release:=InputEventAction.new();release.action="secondary";release.pressed=false;_input(release)
	check(not inspecting and hold.rotation.is_zero_approx() and player.look_enabled and state.held==held_before,"release inspect preserves unique item")
	await qa_at("counter","place","place_surface")
	# Lid permits mouse drag; store intermediate fraction without replacing the item.
	start_drag("lid");move_drag(Vector2(90,0));var fraction:=door_amount("lid");finish_drag()
	check(fraction>0.1 and fraction<.95,"partial manual lid opening")
	var snap:=state.snapshot();var candidate:=State.new();check(candidate.restore(snap) and is_equal_approx(float(candidate.door_fractions.lid),fraction),"partial angle survives serialization")
	snap.erase("door_fractions");check(State.new().restore(snap),"v0.2 save migration")
	state.door_fractions.erase("lid");state.lid_open=false;refresh()
	print("OUTPOST_STAGE03_QA ",qa_checks-before-(qa_fails-prior_fails),"/",qa_checks-before)

func qa_stage04()->void:
	var before:=qa_checks;var prior_fails:=qa_fails;var old:=cabin.visual_profile.index
	check(cabin.sky_env!=null and cabin.sky_shader.shader!=null and cabin.sky_env.sky.sky_material!=null,"real sky material and environment")
	check(cabin.sun.shadow_enabled and cabin.sun.light_energy>0.,"sun and directional shadows")
	check(cabin.key_lights.size()==2 and cabin.key_lights[0].shadow_enabled,"physically placed pendant key lights")
	check(cabin.material_upgrade.materials.size()>8,"actual imported materials modified with PBR maps")
	var normal_count:=0;var rough_count:=0
	for m in cabin.material_upgrade.materials.values():
		if m is StandardMaterial3D and m.normal_enabled and m.normal_texture!=null:normal_count+=1
		if m is StandardMaterial3D and m.roughness_texture!=null:rough_count+=1
	check(normal_count>=4 and rough_count>=3,"normal and roughness textures attached")
	check(cabin.get_node_or_null("alpine_backdrop")!=null,"actual distant mountain mesh")
	var num_before:=0;for group in cabin.forest_groups:num_before+=group.node.multimesh.instance_count
	check(cabin.forest_meshes.size()==24 and cabin.forest_meshes.all(func(mesh):return mesh.get_surface_count()==1),"eight original forest silhouettes with three one-material LODs loaded")
	var prior_shadow:=0.;var prior_forest:=0.
	for i in range(4):
		cabin.visual_profile.choose(i);cabin.apply_visual_settings()
		check(cabin.sun.directional_shadow_max_distance>prior_shadow and float(cabin.visual_profile.values.forest)>prior_forest,"profile %d increased visible shadow/forest distance"%i)
		prior_shadow=cabin.sun.directional_shadow_max_distance;prior_forest=float(cabin.visual_profile.values.forest)
		check(int(get_viewport().msaa_3d)==int(cabin.visual_profile.values.msaa),"profile %d sets MSAA"%i)
	check(cabin.key_lights[1].shadow_enabled,"higher presets add local shadow")
	var num_after:=0;for group in cabin.forest_groups:num_after+=group.node.multimesh.instance_count
	check(num_before==num_after and num_after>100,"all tree instances preserved across profiles")
	cabin.visual_profile.choose(old);cabin.apply_visual_settings()
	check(cabin.sky_env.fog_enabled and cabin.sky_env.fog_density>0.,"depth fog real environment property")
	check(graphics_menu!=null and graphics_menu.sliders.has("shadow"),"graphics menu live controls")
	print("OUTPOST_STAGE04_QA ",qa_checks-before-(qa_fails-prior_fails),"/",qa_checks-before," PBR=",cabin.material_upgrade.materials.size()," normals=",normal_count," roughness=",rough_count)
func capture_stage04()->void:
	var out:="user://captures04";DirAccess.make_dir_recursive_absolute(out)
	await get_tree().physics_frame
	# Same viewpoints as baseline, exact camera projection.
	state.bed=4;player.active=false;alarm_sound.stop();player.eye.position=Vector3(0,1.73,0);refresh();overlay.hide()
	for c in [["cabin_kitchen",Vector3(-.7,0,.7),Vector3(1.7,1.24,-1.92)],["cabin_window",Vector3(-1.7,0,-.55),Vector3(.1,1.7,2.4)],["cabin_exterior",Vector3(7.5,-.54,11.8),Vector3(0,1.7,.0)],["nr700_stationary",Vector3(12.5,-.35,10.5),Vector3(10,.12,7)]]:
		player.position=c[1];player.aim_at(c[2]);await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out+"/"+c[0]+".png");print("CAPTURE04 ",c[0])
	# Warm lighting and landscape from further viewpoint; actual rendered scene.
	player.position=Vector3(14,cabin.surface.height_at(14,17),17);player.aim_at(Vector3(0,1.9,0));await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/cabin_wide.png");print("CAPTURE04 cabin_wide")
	overlay.show();set_pause(true);pause_panel.hide();graphics_menu.open();await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/graphics_menu.png");print("CAPTURE04 graphics_menu")
	await shutdown(0)

func qa_stage05()->void:
	var before:=qa_checks;var prior_fails:=qa_fails
	var actual_head:=body.find_child("ShadowHead",true,false) as MeshInstance3D
	var actual_hand:=hand.find_child("NathanRightHand",true,false) as MeshInstance3D
	var actual_glove:=cabin.objects.glove_r.find_child("PanelSet_01_Glove" if cabin.stage06_hand_preview else "ExpeditionGlove_R",true,false) as MeshInstance3D
	check(actual_head!=null and actual_head.mesh!=null and actual_head.mesh.get_faces().size()>3000,"new continuous anatomical head mesh")
	check(actual_hand!=null and actual_hand.mesh!=null and actual_hand.mesh.get_faces().size()>3000,"new continuous five-finger interaction hand")
	check(actual_glove!=null and actual_glove.mesh!=null and actual_glove.mesh.get_faces().size()>3000,"new anatomical glove geometry")
	var hm:=actual_head.get_active_material(0) as StandardMaterial3D if actual_head!=null else null;var rm:=actual_hand.get_active_material(0) as StandardMaterial3D if actual_hand!=null else null
	check(hm!=null and rm!=null and hm.albedo_texture!=null and hm.albedo_texture==rm.albedo_texture and hm.albedo_texture.get_width()>=2048,"shared genuine 2K skin texture")
	check(cabin.weather!=null and cabin.weather.snow!=null and cabin.weather.steam!=null,"real snow and vapor emitters")
	check(cabin.weather.snow.amount>=100 and cabin.weather.snow.emission_shape==CPUParticles3D.EMISSION_SHAPE_BOX,"world-space snowfall volume")
	check(cabin.weather.phase_for(state,departure.gear,departure.riding)==6 and departure.gear.returned,"actual round-trip selects evening")
	cabin.weather.apply_phase(6,true)
	check(cabin.weather.clock_text().begins_with("17:30") and float(cabin.sky_shader.get_shader_parameter("aurora_strength"))>.5 and (cabin.weather.sky_variant.contains("phase6") or cabin.weather.sky_variant=="shader"),"night phase and actual aurora sky")
	check(cabin.sun.light_energy<.10 and cabin.sky_env.ambient_light_energy<.45,"night light intensity not screen filter")
	check(cabin.get_node_or_null("bedside_lamp")!=null and cabin.get_node_or_null("BedsideWarmLight")!=null,"modelled bedside lamp with real source")
	check(headlamp.model!=null and headlamp.get_parent()==player.camera,"actual headlamp model follows eye")
	check(headlamp.mounted and departure.gear.slots.helmet=="worn","only worn helmet enables lamp")
	headlamp.set_mode(0)
	for i in [1,2,3,0]:
		send_action("headlamp");check(headlamp.mode==i and headlamp.flood.visible==(i>0) and headlamp.spot.visible==(i>=2),"T cycles real headlamp mode %d"%i)
	headlamp.set_mode(2)
	var previous_path:=save_path;save_path="user://stage05_headlamp_qa.json";save_game();headlamp.set_mode(0);restore_game()
	check(headlamp.mode==2 and headlamp.spot.visible,"headlamp mode survives save/load")
	var oldkey:=headlamp.binding;check(not headlamp.bind_key(KEY_W,false),"reject conflicting movement key")
	check(headlamp.bind_key(KEY_Y,false) and headlamp.binding==KEY_Y,"rebind to free physical key")
	headlamp.bind_key(oldkey,false);headlamp.set_mode(0);save_path=previous_path
	print("OUTPOST_STAGE05_QA ",qa_checks-before-(qa_fails-prior_fails),"/",qa_checks-before)
func capture_stage05()->void:
	print("CAPTURE05_ENTER")
	var out:="user://captures05";DirAccess.make_dir_recursive_absolute(out)
	# Exact real scene at initial wake position.
	await get_tree().physics_frame;print("CAPTURE05_PHYSICS_READY");overlay.hide();await RenderingServer.frame_post_draw;print("CAPTURE05_FIRST_DRAW");await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/wake_dark.png");print("CAPTURE05 wake_dark")
	# Show working light zones in same tested interior camera as v0.4.
	state.bed=4;player.active=false;alarm_sound.stop();player.eye.position=Vector3(0,1.73,0);refresh();cabin.weather.apply_phase(1,true)
	player.position=Vector3(-.7,0,.7);player.aim_at(Vector3(1.7,1.24,-1.92));await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/kitchen_twilight.png");print("CAPTURE05 kitchen_twilight")
	save_path="user://stage05_coffee_qa.json";restore_game();player.active=false
	if state.held=="mug":
		player.position=Vector3(-.75,0,.45);player.eye.position=Vector3(0,1.73,-.16);player.aim_at(Vector3(0,1.55,2.4));await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out+"/coffee_anatomical_hand.png");print("CAPTURE05 coffee_anatomical_hand")
	save_path="user://stage05_predeparture.json";restore_game();player.active=false
	if departure.gear.ready_to_ride():
		state.lamp_on=true;refresh();player.position=Vector3(8.35,cabin.surface.height_at(8.35,6.1)+.08,6.1);player.eye.position=Vector3(0,1.735,-.16);player.rotation.y=0.;player.eye.rotation.x=-1.42;headlamp.set_mounted(true);headlamp.set_mode(2);await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out+"/body_new_headlamp.png");print("CAPTURE05 body_new_headlamp")
		player.aim_at(cabin.sled.global_position+Vector3(0,.35,0));await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out+"/snowmobile_headlamp.png");print("CAPTURE05 snowmobile_headlamp")
		player.active=true;await qa_at("mount","place","gear_mount");await wait_idle()
		if departure.riding:
			send_action("lights");headlamp.set_mode(1);await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out+"/night_driver.png");print("CAPTURE05 night_driver")
	save_path="user://outpost7_return_qa.json";restore_game()
	if departure.gear.returned:
		state.lamp_on=true;refresh();headlamp.set_mode(0);player.active=false;player.position=Vector3(14,cabin.surface.height_at(14,17),17);player.eye.position=Vector3(0,1.73,0);player.aim_at(Vector3(0,1.9,0));cabin.weather.apply_phase(6,true)
		await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out+"/cabin_night_aurora.png");print("CAPTURE05 cabin_night_aurora")
	# Separate neutral service-camera proof using the actual imported game rig, not an illustration.
	if departure.gear.ready_to_ride():
		set_pause(true);overlay.hide();player.active=false;player.position=Vector3(0,100,0);player.rotation=Vector3.ZERO
		if body.get_parent()!=player:body.reparent(player,false)
		body.position=Vector3(0,0,.04);body.rotation=Vector3.ZERO;body.display_body=true;body.animate_pose(.1,player,false)
		for mesh in body.groups:
			if String(mesh.name).begins_with("ShadowHead"):mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		cabin.sun.visible=false;cabin.sky_env.background_mode=Environment.BG_COLOR;cabin.sky_env.background_color=Color(.12,.14,.16);cabin.sky_env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;cabin.sky_env.ambient_light_color=Color(.91,.93,.95);cabin.sky_env.ambient_light_energy=.7;cabin.sky_env.fog_enabled=false;cabin.sky_env.tonemap_exposure=1.
		for pos in [Vector3(-2,102.7,-2),Vector3(2,102.0,-1.7),Vector3(0,101.7,2)]:
			var l:=OmniLight3D.new();l.position=pos;l.light_color=Color(.95,.97,1.);l.light_energy=2.;l.omni_range=7.;add_child(l)
		var studio:=Camera3D.new();studio.name="NeutralCharacterQA";studio.fov=38.;studio.near=.04;studio.far=15.;add_child(studio);studio.current=true
		for view in [["neutral_front",Vector3(0,101.02,-3.4),Vector3(0,100.95,0)],["neutral_side",Vector3(3.4,101.02,0),Vector3(0,100.95,0)],["neutral_back",Vector3(0,101.02,3.4),Vector3(0,100.95,0)],["neutral_face",Vector3(0,101.70,-.60),Vector3(0,101.69,0)]]:
			studio.position=view[1];studio.look_at(view[2]);await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out+"/"+view[0]+".png");print("CAPTURE05 ",view[0])
	await shutdown(0)

func capture_stage06_hand()->void:
	var out:="user://captures06";DirAccess.make_dir_recursive_absolute(out)
	save_path="user://stage05_predeparture.json";restore_game();player.active=false
	player.position=Vector3(8.35,cabin.surface.height_at(8.35,6.1)+.08,6.1);player.eye.position=Vector3(0,1.735,-.16);player.rotation.y=0.;player.eye.rotation.x=-.24
	hand.visible=true;hand.position=Vector3(.18,-.20,-.69);hand.rotation=Vector3(-.05,.82,-.10)
	departure.gear.slots.glove_r="worn";departure.refresh()
	headlamp.set_mounted(true);headlamp.set_mode(2);overlay.hide()
	await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/right_hand_preview.png");print("CAPTURE06_RIGHT")
	# Show the same right model at actual sled handlebar using current game camera.
	player.active=true;departure.mount();departure.mount_remaining=0.
	for h in departure.ride_hands:h.visible=true
	cabin.sled.ride_camera.transform=Transform3D(Basis(Quaternion(Vector3.RIGHT,-.72)),Vector3.ZERO)
	await get_tree().process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/sled_grip_preview.png");print("CAPTURE06_SLED")
	await shutdown(0)
