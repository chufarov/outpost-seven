extends CanvasLayer
## Shared seven-entry title, confirmation flow and slot validation. No world dependency.
const Saves=preload("res://data/save_service.gd")
const State=preload("res://missions/day_01/day_state.gd")
const CREAM=Color("e8e8e2")
const MUTED=Color("b0bfce")
const ACCENT=Color("ffb778")
var menu_root:Control
var listing:VBoxContainer
var page:VBoxContainer
var page_heading:Label
var page_body:Label
var page_actions:VBoxContainer
var continue_button:Button
var active:=false
var mode:="home"
var home_focus:=-1
var chapter_label:Label
var status_label:Label
var clock_label:Label

func _input(e:InputEvent)->void:
	if active and mode=="page" and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_ESCAPE:
		show_home();get_viewport().set_input_as_handled()

func build_ui()->void:
	menu_root=Control.new();add_child(menu_root)
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# A dark reading rail, not an opaque panel across the cabin. Control-space
	# anchors use the project's canvas stretch, including its 960×540 safe mode.
	var shade:=TextureRect.new();menu_root.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var grad:=Gradient.new();grad.offsets=PackedFloat32Array([0.,.20,.37,.57,.72,1.]);grad.colors=PackedColorArray([Color(.025,.038,.052,.96),Color(.025,.038,.052,.91),Color(.025,.038,.052,.71),Color(.025,.038,.052,.22),Color(.025,.038,.052,0.),Color(.025,.038,.052,0.)])
	var tex:=GradientTexture2D.new();tex.gradient=grad;tex.width=512;tex.height=8;tex.fill_from=Vector2.ZERO;tex.fill_to=Vector2.RIGHT;shade.texture=tex
	var stack:=VBoxContainer.new();menu_root.add_child(stack)
	stack.anchor_left=.055;stack.anchor_right=.35;stack.anchor_top=.074;stack.anchor_bottom=.91
	stack.add_theme_constant_override("separation",0)
	var overline:=make_label("СЕВЕРНАЯ АЛЯСКА",14,ACCENT);stack.add_child(overline)
	var title:=make_label("ПОСТ № 7",70,CREAM);stack.add_child(title)
	var latin:=make_label("OUTPOST SEVEN",18,MUTED)
	var spaced:=FontVariation.new();spaced.base_font=ThemeDB.fallback_font;spaced.spacing_glyph=4;latin.add_theme_font_override("font",spaced)
	stack.add_child(latin)
	var space:=Control.new();space.custom_minimum_size.y=22;space.mouse_filter=Control.MOUSE_FILTER_IGNORE;stack.add_child(space)
	chapter_label=make_label("Глава I   /   Тёплое окно",18,CREAM);stack.add_child(chapter_label)
	var gap:=Control.new();gap.custom_minimum_size.y=13;gap.mouse_filter=Control.MOUSE_FILTER_IGNORE;stack.add_child(gap)
	listing=VBoxContainer.new();listing.add_theme_constant_override("separation",1);stack.add_child(listing)
	continue_button=add_button(listing,"Продолжить",continue_game)
	add_button(listing,"Новая игра",new_game_request)
	add_button(listing,"Загрузить игру",open_load)
	add_button(listing,"Настройки",open_graphics)
	add_button(listing,"Управление",open_controls)
	add_button(listing,"Авторы",open_credits)
	add_button(listing,"Выход",exit_request)
	for index in listing.get_child_count():
		var entry:=listing.get_child(index) as Button
		entry.pressed.connect(remember_focus.bind(index))
	page=VBoxContainer.new();page.add_theme_constant_override("separation",12);stack.add_child(page)
	page_heading=make_label("",27,CREAM);page.add_child(page_heading)
	page_body=make_label("",17,MUTED);page_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;page.add_child(page_body)
	page_actions=VBoxContainer.new();page_actions.add_theme_constant_override("separation",3);page.add_child(page_actions)
	status_label=make_label("",15,MUTED);menu_root.add_child(status_label)
	status_label.anchor_left=.055;status_label.anchor_right=.62;status_label.anchor_top=1.;status_label.anchor_bottom=1.
	status_label.offset_top=-56;status_label.offset_bottom=-28
	clock_label=make_label(title_clock(),18,CREAM);menu_root.add_child(clock_label)
	clock_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT);clock_label.offset_left=-130;clock_label.offset_top=-59;clock_label.offset_right=-54;clock_label.offset_bottom=-29;clock_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func remember_focus(index:int)->void:
	home_focus=index

func make_label(value:String,size:int,color:Color)->Label:
	var l:=Label.new();l.text=value;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color);l.add_theme_color_override("font_shadow_color",Color(0,0,0,.8));l.add_theme_constant_override("shadow_offset_y",1);l.mouse_filter=Control.MOUSE_FILTER_IGNORE;return l

func button_box(background:Color,border:Color)->StyleBoxFlat:
	var style:=StyleBoxFlat.new();style.bg_color=background;style.border_color=border;style.border_width_left=2;style.content_margin_left=15;style.content_margin_right=12;style.content_margin_top=4;style.content_margin_bottom=4;return style

func add_button(parent:VBoxContainer,value:String,callback:Callable)->Button:
	var b:=Button.new();b.text=value;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.custom_minimum_size.y=41
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_color_override("font_color",CREAM);b.add_theme_color_override("font_hover_color",Color.WHITE);b.add_theme_color_override("font_pressed_color",ACCENT);b.add_theme_color_override("font_disabled_color",Color(.45,.5,.53));b.add_theme_color_override("font_focus_color",Color.WHITE)
	b.add_theme_stylebox_override("normal",button_box(Color.TRANSPARENT,Color.TRANSPARENT))
	b.add_theme_stylebox_override("hover",button_box(Color(.10,.15,.18,.72),ACCENT));b.add_theme_stylebox_override("pressed",button_box(Color(.21,.17,.13,.9),ACCENT));b.add_theme_stylebox_override("disabled",button_box(Color.TRANSPARENT,Color.TRANSPARENT));b.add_theme_stylebox_override("focus",button_box(Color(.13,.18,.22,.78),ACCENT))
	parent.add_child(b);b.pressed.connect(callback);return b

func compatible_save()->Dictionary:
	var data:=Saves.load_data(title_save_path())
	if not data.get("state") is Dictionary or not data.get("player") is Array:return {}
	var candidate:=State.new()
	if not candidate.restore(data.state):return {}
	var coords:Array=data.player
	if coords.size()!=3:return {}
	for component in coords:
		if not (component is float or component is int) or not is_finite(float(component)) or absf(float(component))>1500.:return {}
	return data

func show_home()->void:
	mode="home";on_home();menu_root.show();listing.show();page.hide()
	var saved:=compatible_save()
	continue_button.disabled=saved.is_empty()
	chapter_label.show();status_label.show()
	status_label.text="Сохранений пока нет" if saved.is_empty() else "Сохранено   /   "+checkpoint_name(saved)
	var target:=home_focus
	if target<0 or (listing.get_child(target) as Button).disabled:target=1 if continue_button.disabled else 0
	(listing.get_child(target) as Button).grab_focus()

# A label for the *record on disk*, never for temporary evening title weather.
static func checkpoint_name(saved:Dictionary)->String:
	var state_data:Variant=saved.get("state",{})
	var departure_data:Variant=saved.get("departure",{})
	var evening:Variant=saved.get("evening",{})
	var rescue:Variant=saved.get("rescue",{})
	var gear:Variant=departure_data.get("gear",{}) if departure_data is Dictionary else {}
	if evening is Dictionary:
		if evening.get("complete",false):return "Свободное исследование"
		if evening.get("journal_written",false):return "Вечерний журнал"
	if gear is Dictionary and gear.get("returned",false):return "Возвращение домой"
	if rescue is Dictionary and rescue.get("events",[]) is Array:
		var events:Array=rescue.get("events",[])
		if "victim_handed_off" in events:return "Передача бригаде"
		if "beacon_set" in events:return "Ожидание бригады"
		if "victim_on_shore" in events:return "Ли на берегу"
	if gear is Dictionary and gear.get("arrived",false):return "У озера Лун"
	if departure_data is Dictionary and departure_data.get("riding",false):return "В пути"
	if state_data is Dictionary:
		if state_data.get("support_requested",false) or state_data.get("call_ack",false):return "Вызов к озеру Лун"
		if int(state_data.get("bed",0))>=4:return "Утро у поста"
	return "Пробуждение"

func show_page(title:String,description:String,actions:Array,safe_focus:=0)->void:
	mode="page";listing.hide();chapter_label.hide();status_label.hide();page.show();page_heading.text=title;page_body.text=description
	for child in page_actions.get_children():page_actions.remove_child(child);child.queue_free()
	for action in actions:add_button(page_actions,action[0],action[1])
	if page_actions.get_child_count()>0:page_actions.get_child(clampi(safe_focus,0,page_actions.get_child_count()-1)).grab_focus()

func continue_game()->void:
	if compatible_save().is_empty():open_load();return
	leave_title(true)

func new_game_request()->void:
	if compatible_save().is_empty():leave_title(false);return
	show_page("Новая игра","Начать день заново? Следующее сохранение заменит текущую запись.",[["Начать",func():leave_title(false)],["Отмена",show_home]],1)

func open_load()->void:
	var saved:=compatible_save()
	if saved.is_empty():
		show_page("Загрузить игру","Совместимое сохранение не найдено.",[["Назад",show_home]]);return
	var phase:=checkpoint_name(saved)
	var path:String=title_save_path()
	if not FileAccess.file_exists(path):path+=".bak"
	var date:=Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path),true)
	show_page("Загрузить игру","СЛОТ 01\n"+phase+"\nЗапись: "+date+" (UTC)",[["Загрузить",continue_game],["Назад",show_home]])

func open_credits()->void:
	show_page("Авторы и технологии","ПОСТ № 7 • игровая разработка\n\nДвижок: Godot Engine 4\n3D-моделирование: Blender\nМатериалы: Poly Haven (CC0), MakeHuman.\n\nЛицензии сторонних компонентов и ресурсов — в материалах проекта.",[["Назад",show_home]])

func exit_request()->void:
	show_page("Выход из игры","Закрыть приложение? Сохранённый прогресс останется на диске.",[["Выйти",quit_game],["Отмена",show_home]],1)


func title_clock()->String:return ""
func title_save_path()->String:return Saves.PATH
func on_home()->void:pass
func quit_game()->void:get_tree().quit()
func open_graphics()->void:pass
func open_controls()->void:pass
func leave_title(_load_saved:bool)->void:pass
