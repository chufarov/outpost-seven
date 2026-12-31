extends PanelContainer
class_name OutpostGraphicsMenu
signal closed
var apply_to_world:Callable
var data:OutpostVisualProfiles
var sliders:Dictionary={}
var checks:Dictionary={}
var preset:OptionButton
var resolution:OptionButton
var mode:OptionButton
var fps:OptionButton
var aa:OptionButton
var modesizes:Array[Vector2i]=[Vector2i(960,540),Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]
var fps_values:Array[int]=[0,30,40,60,90,120,144]
var confirm:ConfirmationDialog
var revert_timer:Timer
var previous_window:Dictionary={}
var pending_video:=false
var renderer_label:Label
func setup(w:Node,p:Node)->void:
	setup_profile(w.visual_profile,func():w.apply_visual_settings();p.camera.far=float(data.values.far))

func setup_profile(profile:OutpostVisualProfiles,on_apply:=Callable())->void:
	data=profile;apply_to_world=on_apply
	set_anchors_preset(Control.PRESET_CENTER);offset_left=-320;offset_right=320;offset_top=-320;offset_bottom=320
	var st:=StyleBoxFlat.new();st.bg_color=Color(.045,.065,.085,.97);st.border_color=Color(.29,.38,.43);st.set_border_width_all(1);st.content_margin_left=20;st.content_margin_right=20;st.content_margin_top=12;st.content_margin_bottom=12;add_theme_stylebox_override("panel",st)
	var root:=VBoxContainer.new();add_child(root)
	var title:=Label.new();title.text="ГРАФИКА";title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;title.add_theme_font_size_override("font_size",24);root.add_child(title)
	renderer_label=Label.new();renderer_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;renderer_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;renderer_label.text="Рендерер: "+RenderingServer.get_current_rendering_method()+" • "+("SSAO/SSR доступны в High/Ultra" if RenderingServer.get_current_rendering_method()=="forward_plus" else "SSAO/SSR недоступны; Forward+ требует перезапуска");root.add_child(renderer_label)
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size.y=470;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;root.add_child(scroll)
	var v:=VBoxContainer.new();v.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(v)
	preset=option(v,"Графический профиль",OutpostVisualProfiles.NAMES);preset.item_selected.connect(func(i:int):fill_preset(i))
	resolution=option(v,"Разрешение окна",["960 × 540","1280 × 720","1600 × 900","1920 × 1080","2560 × 1440","3840 × 2160"])
	mode=option(v,"Режим экрана",["Оконный","Без рамки","Полноэкранный"])
	fps=option(v,"Ограничение FPS",["Без ограничения","30","40","60","90","120","144"])
	aa=option(v,"MSAA (3D)",["Отключено","2×","4×","8×"])
	for a in [["forest","Детализация леса, м",15.,75.,1.],["shadow","Дальность теней, м",24.,150.,1.],["fog","Плотность воздушной перспективы",0.,.008,.0002],["cloud","Облачность",0.,1.,.02],["exposure","Экспозиция",.65,1.35,.025],["render_scale","Разрешение 3D (%), интерфейс остаётся чётким",.65,1.,.05]]:
		var label:=Label.new();label.text=a[1];v.add_child(label)
		var row:=HBoxContainer.new();v.add_child(row);var slider:=HSlider.new();slider.min_value=a[2];slider.max_value=a[3];slider.step=a[4];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(slider);sliders[a[0]]=slider
		var value:=Label.new();value.custom_minimum_size.x=65;row.add_child(value);var key:String=a[0];slider.value_changed.connect(func(n:float):value.text="%d%%"%roundi(n*100.) if key=="render_scale" else "%.4f"%n if key=="fog" else "%.2f"%n if key in ["exposure","cloud"] else "%.0f"%n)
	for a in [["local","Все основные локальные тени"],["vsync","Вертикальная синхронизация"]]:
		var cb:=CheckButton.new();cb.text=a[1];v.add_child(cb);checks[a[0]]=cb
	var note:=Label.new();note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;note.text="Экономный сохраняет мир и механику; High/Ultra увеличивают дальность леса, теней и сглаживание. Масштаб 3D ниже 100% уменьшает нагрузку и детализацию изображения, но интерфейс остаётся чётким. Реальный FPS зависит от оборудования. Смена видеорежима требует подтверждения.";v.add_child(note)
	var row:=HBoxContainer.new();root.add_child(row)
	for a in ["Применить","Назад"]:
		var button:=Button.new();button.text=a;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(button)
		if a=="Применить":button.pressed.connect(apply)
		else:button.pressed.connect(close)
	confirm=ConfirmationDialog.new();confirm.title="Подтвердите видеорежим";confirm.dialog_text="Сохранить новый режим? Через 12 секунд будет восстановлен предыдущий.";add_child(confirm);confirm.confirmed.connect(accept_video);confirm.canceled.connect(rollback_video);confirm.close_requested.connect(rollback_video)
	revert_timer=Timer.new();revert_timer.one_shot=true;revert_timer.wait_time=12.;add_child(revert_timer);revert_timer.timeout.connect(rollback_video)
	hide()
func option(parent:Control,label:String,items:Array)->OptionButton:
	var row:=HBoxContainer.new();parent.add_child(row);var l:=Label.new();l.text=label;l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(l);var o:=OptionButton.new();o.custom_minimum_size.x=240;for a in items:o.add_item(str(a))
	row.add_child(o);return o
func fill_preset(i:int)->void:
	var v:Dictionary=OutpostVisualProfiles.PRESETS[i]
	for k in sliders:sliders[k].value=v[k]
	aa.select(int(v.msaa));checks.local.button_pressed=bool(v.local)
func open()->void:
	preset.select(data.index)
	for k in sliders:sliders[k].value=data.values[k]
	aa.select(int(data.values.msaa));checks.local.button_pressed=bool(data.values.local);checks.vsync.button_pressed=data.vsync
	fps.select(maxi(0,fps_values.find(data.fps_limit)))
	var s:=DisplayServer.window_get_size();var nearest:=0;var best:=INF
	for i in range(modesizes.size()):
		var d:=Vector2(s-modesizes[i]).length_squared()
		if d<best:nearest=i;best=d
	resolution.select(nearest)
	mode.select(2 if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else 1 if DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS) else 0)
	show()
func apply()->void:
	data.choose(preset.selected)
	for k in sliders:data.values[k]=sliders[k].value
	data.values.msaa=aa.selected;data.values.local=checks.local.button_pressed;data.fps_limit=fps_values[fps.selected];data.vsync=checks.vsync.button_pressed
	if apply_to_world.is_valid():apply_to_world.call()
	Engine.max_fps=data.fps_limit
	if DisplayServer.get_name().to_lower()=="headless":data.save_file();return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data.vsync else DisplayServer.VSYNC_DISABLED)
	var old_size:=DisplayServer.window_get_size();var old_mode:=DisplayServer.window_get_mode();var old_border:=DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS)
	var desired_index:=mode.selected;var newsize:=modesizes[resolution.selected]
	var maxsize:=DisplayServer.screen_get_size()
	if newsize.x>maxsize.x or newsize.y>maxsize.y:newsize=Vector2i(mini(newsize.x,maxsize.x),mini(newsize.y,maxsize.y))
	var newmode:=DisplayServer.WINDOW_MODE_FULLSCREEN if desired_index==2 else DisplayServer.WINDOW_MODE_WINDOWED
	if old_mode!=newmode or old_border!=(desired_index==1) or (newmode==DisplayServer.WINDOW_MODE_WINDOWED and old_size!=newsize):
		previous_window={"size":old_size,"mode":old_mode,"border":old_border};pending_video=true
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS,desired_index==1)
		DisplayServer.window_set_size(newsize);DisplayServer.window_set_mode(newmode)
		confirm.popup_centered();revert_timer.start()
	else:data.save_file()
func accept_video()->void:
	if not pending_video:return
	pending_video=false;revert_timer.stop();data.video_size=DisplayServer.window_get_size();data.video_mode=DisplayServer.window_get_mode();data.video_border=DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS);data.save_file()
func rollback_video()->void:
	if not pending_video:return
	pending_video=false;revert_timer.stop();confirm.hide()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED);DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS,previous_window.border);DisplayServer.window_set_size(previous_window.size);DisplayServer.window_set_mode(previous_window.mode);data.save_file();open()
func close()->void:
	if pending_video:rollback_video()
	hide();closed.emit()
