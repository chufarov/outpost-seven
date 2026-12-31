extends "res://ui/title_navigation.gd"
## Lightweight default entry: an actual Godot frame of this station + live snow.
## No gameplay scene, cameras, audio streams, characters or terrain until play.
const WORLD:="res://scenes/Main.tscn" # Do not preload.
const Builder=preload("res://ui/camera_controls_builder.gd")
const Graphics=preload("res://graphics/graphics_menu.gd")
const Controls=preload("res://ui/interaction_settings.gd")
const Profile=preload("res://interactions/interaction_profile.gd")
const Look=preload("res://actors/player.gd")
const Lamp=preload("res://graphics/headlamp.gd")
var options:Control
var graphics_menu:PanelContainer
var interaction_menu:PanelContainer
var settings_panel:PanelContainer
var settings_widgets:Dictionary={}
var headlamp_binding_button:Button
var rebinding_headlamp:=false
var player:Node # Detached settings model; never add a physics actor to the title.
var headlamp:Node
var visual:=OutpostVisualProfiles.new()
var load_saved_next:=false
var staged_world:Node
# Main is a tiny root script; importing its entire GDScript dependency graph on
# a worker leaked script objects at shutdown in Godot 4.8. Stream actual GLB
# data on the worker, then instantiate scripts on the main thread in visible phases.
const FIRST_ASSETS:=["res://assets/terrain_near_stage18.glb","res://assets/cabin_shell.glb"]
var warm_assets:Array[Resource]=[]
var asset_index:=0
var requesting:=false
var save_path:=Saves.PATH

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	for flag in args:
		if flag.begins_with("--qa") or flag.begins_with("--benchmark") or flag.begins_with("--capture") or flag in ["--resume","--smoke","--live-title"]:
			# Preserve existing CLI automation, benchmark camera and opt-in live 3D title.
			get_tree().call_deferred("change_scene_to_file",WORLD);return
	active=true
	visual.load_file();visual.initial_video()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var bg:=TextureRect.new();add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture=load("res://ui/station_title.webp");bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var snow:=preload("res://ui/title_snow.gd").new();bg.add_child(snow);snow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	options=Control.new();options.mouse_filter=Control.MOUSE_FILTER_IGNORE
	build_ui();add_child(options);options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_home()

func title_clock()->String:return "17:30"
func title_save_path()->String:return save_path
func on_home()->void:
	options.hide()
	if is_instance_valid(settings_panel):settings_panel.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func open_graphics()->void:
	if graphics_menu==null:
		graphics_menu=Graphics.new();options.add_child(graphics_menu);graphics_menu.setup_profile(visual)
		graphics_menu.closed.connect(show_home)
	mode="graphics";menu_root.hide();options.show();graphics_menu.open()

func prepare_controls()->void:
	if player!=null:return
	Look.register_input()
	player=Look.new();player.camera=Camera3D.new();player.add_child(player.camera);player.load_settings()
	headlamp=Lamp.new();headlamp.load_binding()
	Profile.register_vehicle_defaults()
	if not InputMap.has_action("cycle_target"):
		InputMap.add_action("cycle_target");var ev:=InputEventKey.new();ev.physical_keycode=KEY_TAB;InputMap.action_add_event("cycle_target",ev)
	var profile:=Profile.new();profile.load_from();profile.apply_input_bindings()
	Builder.build(self,options)
	interaction_menu=Controls.new();options.add_child(interaction_menu);interaction_menu.setup(profile)
	interaction_menu.closed.connect(open_controls)

func open_controls()->void:
	prepare_controls();mode="controls";menu_root.hide();options.show();fill_controls();settings_panel.show()
func fill_controls(defaults:=false)->void:Builder.fill(self,defaults)
func open_interaction_settings()->void:
	rebinding_headlamp=false;settings_panel.hide();mode="interaction";interaction_menu.open()
func close_control_settings()->void:
	rebinding_headlamp=false;settings_panel.hide();show_home()
func apply_control_settings()->void:
	player.sensitivity=settings_widgets.x.value;player.sensitivity_y=settings_widgets.y.value
	player.horizontal_fov=settings_widgets.fov.value;player.bob_strength=settings_widgets.bob.value
	player.alt_return=settings_widgets["return"].value;player.look_mode=settings_widgets.mode.selected
	player.invert_y=settings_widgets.invert.button_pressed;player.dynamic_fov=settings_widgets.dynamic.button_pressed
	player.save_settings();close_control_settings()

func _input(e:InputEvent)->void:
	if not active:return
	if mode=="interaction":return # Owns Escape and rebinding.
	if e is InputEventKey and e.pressed and not e.echo:
		if mode=="controls" and rebinding_headlamp:
			if e.physical_keycode==KEY_ESCAPE or headlamp.bind_key(e.physical_keycode):rebinding_headlamp=false
			if not rebinding_headlamp:headlamp_binding_button.text="Налобный фонарь: "+OS.get_keycode_string(headlamp.binding)+" (изменить)"
			get_viewport().set_input_as_handled();return
		if e.physical_keycode==KEY_ESCAPE:
			if mode=="graphics" and not graphics_menu.pending_video:graphics_menu.close();get_viewport().set_input_as_handled();return
			if mode=="controls":close_control_settings();get_viewport().set_input_as_handled();return
	super(e)

func leave_title(saved:bool)->void:
	if not active or requesting:return
	active=false;load_saved_next=saved
	show_page("Загрузка главы","Читаем мир поста…",[])
	# Present a loading page first; never construct or preload Main on an idle title.
	await get_tree().process_frame
	if not is_inside_tree():return
	asset_index=0;warm_assets.clear();request_next_asset()

func request_next_asset()->void:
	var err:=ResourceLoader.load_threaded_request(FIRST_ASSETS[asset_index],"PackedScene",false)
	if err!=OK:load_failure("Не удалось начать загрузку объекта поста.");return
	requesting=true

func _process(_dt:float)->void:
	if not requesting:return
	var path:String=FIRST_ASSETS[asset_index]
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:pass
		ResourceLoader.THREAD_LOAD_LOADED:
			requesting=false
			var asset:=ResourceLoader.load_threaded_get(path)
			if asset==null:load_failure("Не удалось прочитать объект поста.");return
			warm_assets.append(asset);asset_index+=1
			if asset_index<FIRST_ASSETS.size():request_next_asset();return
			var packed:=load(WORLD) as PackedScene
			if packed==null:load_failure("Файл сцены недоступен.");return
			staged_world=packed.instantiate()
			if staged_world==null or not staged_world.has_signal("boot_ready"):
				if is_instance_valid(staged_world):staged_world.free()
				staged_world=null;load_failure("Не удалось подготовить сцену.");return
			staged_world.set_meta(&"boot_request",load_saved_next)
			staged_world.save_path=save_path
			staged_world.hide();staged_world.process_mode=Node.PROCESS_MODE_DISABLED
			staged_world.boot_progress.connect(stage_progress)
			staged_world.boot_ready.connect(commit_world)
			get_tree().root.add_child(staged_world)
		ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:load_failure("Не удалось прочитать мир.")
func stage_progress(detail:String)->void:
	page_body.text=detail+"…"
	if detail=="Обстановка дома":warm_assets.clear() # Day now owns instantiated meshes/materials.
func commit_world()->void:
	get_tree().current_scene=staged_world
	staged_world.process_mode=Node.PROCESS_MODE_INHERIT;staged_world.show()
	staged_world=null
	queue_free()
func load_failure(reason:String)->void:
	active=true;requesting=false;warm_assets.clear();show_page("Ошибка загрузки",reason,[["В меню",show_home]])
func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():get_tree().quit()
func _exit_tree()->void:
	if is_instance_valid(player):player.free()
	if is_instance_valid(headlamp):headlamp.free()
