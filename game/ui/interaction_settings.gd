extends PanelContainer
class_name OutpostInteractionSettings
## Settings are edited in a draft. Apply persists; Cancel never changes gameplay.
signal applied
signal closed
const Profile=preload("res://interactions/interaction_profile.gd")
const SLIDERS=[
	["detection_distance","Дальность обнаружения, м",1.5,4.,.1],
	["interaction_radius_scale","Размер области предмета, ×",1.,2.,.05],
	["cone_degrees","Угол выбора, °",5.,35.,1.],
	["selection_sensitivity","Точность смены цели",.1,1.,.05],
	["stabilization_seconds","Стабилизация цели, с",0.,1.,.05],
	["hint_hold_seconds","Удержание подсказки, с",0.,1.,.05],
	["aim_assist","Помощь при выборе (без движения камеры)",0.,1.,.05],
	["hint_size","Размер подсказки",16.,32.,1.]
]
const TOGGLES=[
	["auto_select_nearest","Автоматический выбор ближайшей цели"],
	["cycle_candidates","Переключение доступных предметов"],
	["crosshair","Центральная точка"],
	["show_hints","Подсказки управления"],
	["show_item_name","Дополнительное название цели"]
]
var profile:Profile
var draft:Profile
var config_path:=Profile.DEFAULT_PATH
var preset_button:OptionButton
var vehicle_mode_button:OptionButton
var rows:Dictionary={}
var buttons:Dictionary={}
var labels:Dictionary={}
var binding_pending:=""
var message:Label
var updating:=false
var list:VBoxContainer

func setup(p:Profile,path:String=Profile.DEFAULT_PATH)->void:
	profile=p;config_path=path
	draft=p.duplicate(true) as Profile
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left=-360;offset_right=360;offset_top=-320;offset_bottom=320
	var style:=StyleBoxFlat.new();style.bg_color=Color(.055,.078,.10,.98);style.border_color=Color(.35,.43,.48);style.set_border_width_all(1)
	style.content_margin_left=20;style.content_margin_right=20;style.content_margin_top=14;style.content_margin_bottom=14
	add_theme_stylebox_override("panel",style)
	var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",10);add_child(stack)
	var title:=Label.new();title.text="ВЗАИМОДЕЙСТВИЕ И УПРАВЛЕНИЕ";title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;title.add_theme_font_size_override("font_size",24);stack.add_child(title)
	preset_button=OptionButton.new()
	for name in Profile.NAMES:preset_button.add_item(name)
	stack.add_child(preset_button);preset_button.item_selected.connect(select_preset)
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;stack.add_child(scroll)
	list=VBoxContainer.new();list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",9);scroll.add_child(list)
	for spec in SLIDERS:add_slider(spec)
	heading("ИНТЕРФЕЙС И ВЫБОР")
	for spec in TOGGLES:
		var b:=CheckButton.new();b.text=spec[1];list.add_child(b);rows[spec[0]]=b
		b.toggled.connect(toggle_value.bind(spec[0]))
	heading("УПРАВЛЕНИЕ СНЕГОХОДОМ")
	vehicle_mode_button=OptionButton.new()
	for name in Profile.VEHICLE_MODES:vehicle_mode_button.add_item(name)
	list.add_child(vehicle_mode_button);vehicle_mode_button.item_selected.connect(select_vehicle_mode)
	var mode_note:=Label.new();mode_note.text="Обычный: автоматический запуск, тормоз, реверс и безопасный выход. Реалистичный: чека, зажигание, стартер, ручной реверс и остановка.";mode_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;list.add_child(mode_note)
	heading("ПЕРЕНАЗНАЧЕНИЕ УПРАВЛЕНИЯ")
	var explain:=Label.new();explain.text="Выберите действие и нажмите свободную клавишу или кнопку мыши. Esc отменяет назначение.";explain.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;list.add_child(explain)
	for action in Profile.ACTIONS:
		if not InputMap.has_action(action):continue
		var b:=Button.new();list.add_child(b);buttons[action]=b;b.pressed.connect(begin_binding.bind(action))
	var note:=Label.new();note.text="Автошаг, автоматический наклон и подсветка контуров пока недоступны. Помощь не перемещает камеру и не проходит сквозь препятствия.";note.modulate=Color(.65,.73,.77);note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;list.add_child(note)
	message=Label.new();message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;stack.add_child(message)
	var actions:=HBoxContainer.new();stack.add_child(actions)
	for pair in [["Применить",apply],["Отмена",close],["Свободный (сброс)",reset_preset]]:
		var b:=Button.new();b.text=pair[0];b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(b);b.pressed.connect(pair[1])
	hide();set_process_input(false)

func heading(value:String)->void:
	var h:=Label.new();h.text=value;h.modulate=Color(.85,.70,.50);h.add_theme_font_size_override("font_size",18);list.add_child(h)

func add_slider(spec:Array)->void:
	var key:String=spec[0]
	var caption:=Label.new();caption.text=spec[1];list.add_child(caption)
	var row:=HBoxContainer.new();list.add_child(row)
	var slider:=HSlider.new();slider.min_value=spec[2];slider.max_value=spec[3];slider.step=spec[4];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(slider);rows[key]=slider
	var value:=Label.new();value.custom_minimum_size.x=58;row.add_child(value);labels[key]=value
	slider.value_changed.connect(change_value.bind(key))

func select_preset(index:int)->void:
	if updating:return
	draft.apply_preset(index);fill()

func select_vehicle_mode(index:int)->void:
	if not updating:draft.vehicle_mode=clampi(index,0,1)

func reset_preset()->void:
	draft.apply_preset(2);draft.hint_size=20;draft.crosshair=true;draft.show_hints=true;draft.show_item_name=true;fill()

func change_value(value:float,key:String)->void:
	labels[key].text=("%.0f" if key in ["cone_degrees","hint_size"] else "%.2f")%value
	if updating:return
	draft.set(key,int(value) if key=="hint_size" else value)
	if key!="hint_size":draft.preset=3;preset_button.select(3)

func toggle_value(on:bool,key:String)->void:
	if updating:return
	draft.set(key,on)
	if key in ["auto_select_nearest","cycle_candidates"]:draft.preset=3;preset_button.select(3)

func fill()->void:
	updating=true;preset_button.select(draft.preset);vehicle_mode_button.select(draft.vehicle_mode)
	for key in rows:
		if rows[key] is HSlider:
			rows[key].set_value_no_signal(draft.get(key));change_value(float(draft.get(key)),key)
		else:rows[key].set_pressed_no_signal(draft.get(key))
	for action in buttons:buttons[action].text=Profile.ACTIONS[action]+": "+Profile.binding_text(draft.requested_event(action))
	updating=false

func open()->void:
	draft.copy_preferences_from(profile);binding_pending="";message.text="";fill();show();set_process_input(true);preset_button.grab_focus()

func close()->void:
	binding_pending="";hide();set_process_input(false);closed.emit()

func apply()->void:
	var status:=draft.save_to(config_path)
	if status!=OK:message.text="Не удалось сохранить настройки (%d)."%status;return
	profile.copy_preferences_from(draft);profile.apply_input_bindings();applied.emit();close()

func begin_binding(action:String)->void:
	binding_pending=action;message.text="Назначение: "+Profile.ACTIONS[action]+". Нажмите свободную клавишу."

func _input(event:InputEvent)->void:
	if not visible:return
	if binding_pending!="":
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
			if event is InputEventKey and event.physical_keycode==KEY_ESCAPE:
				binding_pending="";message.text="Назначение отменено."
			elif draft.bind(binding_pending,event):
				binding_pending="";message.text="Клавиша назначена. Нажмите «Применить».";fill()
			else:message.text="Клавиша занята или не поддерживается. Выберите другую."
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):close();get_viewport().set_input_as_handled()
