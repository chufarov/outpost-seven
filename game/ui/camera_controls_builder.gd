extends RefCounted
## One camera / headlamp options layout for title and in-game pause.
static func build(host:Node,root:Control)->void:
	host.settings_panel=PanelContainer.new();root.add_child(host.settings_panel);host.settings_panel.set_anchors_preset(Control.PRESET_CENTER);host.settings_panel.offset_left=-290;host.settings_panel.offset_right=290;host.settings_panel.offset_top=-280;host.settings_panel.offset_bottom=280;host.settings_panel.hide()
	var style:=StyleBoxFlat.new();style.bg_color=Color(.055,.078,.10,.96);style.border_color=Color(.35,.43,.48);style.set_border_width_all(1);style.content_margin_left=18;style.content_margin_right=18;style.content_margin_top=14;style.content_margin_bottom=14;host.settings_panel.add_theme_stylebox_override("panel",style)
	var v:=VBoxContainer.new();host.settings_panel.add_child(v)
	var title:=Label.new();title.text="КАМЕРА И УПРАВЛЕНИЕ";title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;title.add_theme_font_size_override("font_size",22);v.add_child(title)
	for a in [["x","Чувствительность X",.0005,.008,.0001],["y","Чувствительность Y",.0005,.008,.0001],["fov","Горизонтальный угол обзора",65.,110.,1.],["bob","Интенсивность движения камеры",0.,1.,.05],["return","Возврат свободного взгляда",3.,30.,1.]]:
		var l:=Label.new();l.text=a[1];v.add_child(l);var row:=HBoxContainer.new();v.add_child(row)
		var slider:=HSlider.new();slider.min_value=a[2];slider.max_value=a[3];slider.step=a[4];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(slider);host.settings_widgets[a[0]]=slider
		var val:=Label.new();val.custom_minimum_size.x=58;row.add_child(val);var key:String=a[0];slider.value_changed.connect(func(n:float):val.text=("%.4f"%n if key in ["x","y"] else "%d%%"%int(n*100) if key=="bob" else "%.0f"%n))
	var modes:=OptionButton.new();for mode in ["Прямой ввод","Лёгкое сглаживание","Кинематографическое сглаживание"]:modes.add_item(mode)
	v.add_child(modes);host.settings_widgets.mode=modes
	for a in [["invert","Инверсия вертикальной оси"],["dynamic","Динамический FOV при беге"]]:
		var btn:=CheckButton.new();btn.text=a[1];v.add_child(btn);host.settings_widgets[a[0]]=btn
	var access_button:=Button.new();access_button.text="Снегоход, взаимодействие и клавиши";v.add_child(access_button);access_button.pressed.connect(host.open_interaction_settings)
	host.headlamp_binding_button=Button.new();host.headlamp_binding_button.text="Налобный фонарь: "+OS.get_keycode_string(host.headlamp.binding)+" (изменить)";v.add_child(host.headlamp_binding_button);host.headlamp_binding_button.pressed.connect(func():host.rebinding_headlamp=true;host.headlamp_binding_button.text="Нажмите свободную клавишу (Esc — отмена)")
	var hint_label:=Label.new();hint_label.text="Alt — осмотр • Ctrl — присесть • Z — на колено\nCaps Lock — медленно • C — быстрый шаг • Shift — бег";hint_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.add_child(hint_label)
	var actions:=HBoxContainer.new();v.add_child(actions);for name in ["Применить","Отменить","По умолчанию"]:
		var b:=Button.new();b.text=name;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(b)
		match name:
			"Применить":b.pressed.connect(host.apply_control_settings)
			"Отменить":b.pressed.connect(host.close_control_settings)
			"По умолчанию":b.pressed.connect(func():host.fill_controls(true))
static func fill(host:Node,defaults:=false)->void:
	host.settings_widgets.x.value=.0022 if defaults else host.player.sensitivity;host.settings_widgets.y.value=.0022 if defaults else host.player.sensitivity_y;host.settings_widgets.fov.value=88. if defaults else host.player.horizontal_fov;host.settings_widgets.bob.value=.55 if defaults else host.player.bob_strength;host.settings_widgets["return"].value=12. if defaults else host.player.alt_return;host.settings_widgets.mode.select(0 if defaults else host.player.look_mode);host.settings_widgets.invert.button_pressed=false if defaults else host.player.invert_y;host.settings_widgets.dynamic.button_pressed=true if defaults else host.player.dynamic_fov
