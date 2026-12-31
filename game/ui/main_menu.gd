extends "res://ui/title_navigation.gd"
class_name OutpostMainMenu
## A title presented over the actual running world. Gameplay stays paused;
## the title-camera and evening weather never modify narrative progress.
var game:Node
var camera:Camera3D
var hud_nodes:Array[CanvasItem]=[]
var hud_visibility:Array[bool]=[]
var previous_body_visible:=false
var previous_hand_visible:=false
var previous_weather:Dictionary={}
var previous_weather_timing:Dictionary={}
var backdrop_tick:=0.0

func setup(g:Node)->void:
	game=g
	layer=10
	active=true
	previous_body_visible=g.body.visible
	previous_hand_visible=g.hand.visible
	for item in [g.objective,g.hint,g.notice,g.subtitle,g.cross]:
		hud_nodes.append(item);hud_visibility.append(item.visible);item.hide()
	var weather:ArcticWeather=g.cabin.weather
	previous_weather_timing=weather.snapshot_timing()
	previous_weather={"age":weather.age,"phase_elapsed":weather.phase_elapsed,"last_sky_update":weather.last_sky_update,"next_weather_tick":weather.next_weather_tick,"light_tick":weather.light_tick,"breath_timer":weather.breath_timer,"breath_pulse":weather.breath_pulse}
	g.set_pause(true);g.pause_panel.hide();g.overlay.hide()
	g.alarm_sound.stop();g.radio_sound.stop()
	g.body.hide();g.hand.hide()
	camera=Camera3D.new();camera.name="TitleExterior";g.add_child(camera)
	camera.position=Vector3(11.5,g.cabin.surface.height_at(11.5,16.)+1.75,16.)
	camera.fov=56.;camera.near=.04;camera.far=g.player.camera.far
	camera.look_at(Vector3(-1.6,2.,1.2));camera.make_current()
	g.cabin.porch.visible=true
	# Title lighting is a preview, not a story switch. leave_title calls refresh().
	g.cabin.set_interior_light(true)
	weather.apply_phase(6,true)
	build_ui()
	show_home()

func blocks_game_input(e:InputEvent)->bool:
	# Day's existing options retain their own Escape and keybinding handlers,
	# but its gameplay/save/quickload shortcuts must not run on the title.
	if not active:return false
	if mode=="graphics" or mode=="controls":
		return not(e.is_action_pressed("pause") or game.rebinding_headlamp)
	return true

func _process(dt:float)->void:
	if not active or not is_instance_valid(game):return
	game.pause_panel.hide()
	if mode=="interaction" and not game.interaction_menu.visible:show_home()
	elif mode=="graphics" and not game.graphics_menu.visible:show_home()
	elif mode=="controls" and not game.settings_panel.visible:show_home()
	# Live particles, sky and ambient light on the menu's own exterior camera.
	# Snow is forced ON at evening's gentle intensity solely for this view.
	backdrop_tick+=dt
	if backdrop_tick>=.125:
		var weather:ArcticWeather=game.cabin.weather
		weather.tick(backdrop_tick,game.state,{"returned":true,"arrived":false},false,camera,false)
		if not weather.headless:
			weather.snow.emitting=true;weather.breath.emitting=false
		clock_label.text=weather.clock_text()
		backdrop_tick=0.

func open_graphics()->void:
	mode="graphics";menu_root.hide();game.overlay.show();game.pause_panel.hide();game.graphics_menu.open()
	for item in hud_nodes:item.hide()

func open_interactions()->void:
	mode="interaction";menu_root.hide();game.overlay.show();game.open_interaction_settings()
	for item in hud_nodes:item.hide()
func open_controls()->void:
	mode="controls";menu_root.hide();game.overlay.show();game.open_control_settings()
	for item in hud_nodes:item.hide()

func leave_title(load_saved:bool)->void:
	if not active:return
	active=false;menu_root.hide();game.overlay.show();game.pause_panel.hide()
	game.body.visible=previous_body_visible;game.hand.visible=previous_hand_visible
	for i in range(hud_nodes.size()):hud_nodes[i].visible=hud_visibility[i]
	game.player.camera.make_current();camera.queue_free()
	var weather:ArcticWeather=game.cabin.weather
	weather.restore_timing(previous_weather_timing,weather.phase_for(game.state,game.departure.gear,game.departure.riding))
	for key in previous_weather:
		if key not in ["age","phase_elapsed","last_sky_update"]:weather.set(key,previous_weather[key])
	game.cabin.porch.visible=game.state.lamp_on
	game.set_pause(false)
	if load_saved:game.restore_game()
	game.refresh()
	if game.state.bed==0:game.alarm_sound.play()
	queue_free()

func capture_title()->void:
	# Diagnostic only; actual rendered frame, not marketing mock-up.
	if DisplayServer.get_name().to_lower()=="headless":
		push_error("CAPTURE_MENU needs a graphical rendering driver.");game.shutdown(1);return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	var out:="user://captures_menu";DirAccess.make_dir_recursive_absolute(out)
	var image:=game.get_viewport().get_texture().get_image()
	var result:=image.save_png(out+"/title.png")
	print("CAPTURE_MENU ",result," ",image.get_size())
	await game.shutdown(0 if result==OK else 1)

func title_clock()->String:return game.cabin.weather.clock_text()
func title_save_path()->String:return game.save_path
func on_home()->void:game.overlay.hide()
func quit_game()->void:game.shutdown(0)
