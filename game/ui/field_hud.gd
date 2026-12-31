extends RefCounted
## Presentation only. Existing labels, shortcuts, save callbacks and preferences
## stay owned by the mission; no new per-frame script accompanies this layout.
static func finish_layout(game:Node,root:Control,pause_rows:VBoxContainer,heading:Label,chapter:Label)->Control:
	var cross:Label=game.cross
	cross.text="";cross.add_theme_font_size_override("font_size",1);cross.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left=-3.;cross.offset_top=-3.;cross.offset_right=3.;cross.offset_bottom=3.
	var outer:=ColorRect.new();outer.name="CrosshairRim";cross.add_child(outer)
	outer.mouse_filter=Control.MOUSE_FILTER_IGNORE;outer.color=Color(.04,.06,.08,.72)
	outer.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	outer.offset_left=-2.;outer.offset_top=-2.;outer.offset_right=2.;outer.offset_bottom=2.
	var dot:=ColorRect.new();dot.name="CenterDot";outer.add_child(dot);dot.mouse_filter=Control.MOUSE_FILTER_IGNORE;dot.color=Color(.96,.97,.94,.96)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.offset_left=-1.;dot.offset_top=-1.;dot.offset_right=1.;dot.offset_bottom=1.
	# Let captions take their actual wrapped height. Driving help and on-foot
	# prompts are mutually exclusive; neither can paint over a line of dialogue.
	var rail:=VBoxContainer.new();rail.name="FieldMessages";root.add_child(rail)
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE;rail.alignment=BoxContainer.ALIGNMENT_END;rail.add_theme_constant_override("separation",7)
	rail.anchor_left=.075;rail.anchor_right=.925;rail.anchor_top=1.;rail.anchor_bottom=1.;rail.offset_top=-168;rail.offset_bottom=-17
	for line:Label in [game.vehicle_help,game.hint,game.subtitle]:
		line.reparent(rail,false);line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		line.custom_minimum_size=Vector2.ZERO;line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("outline_size",4);line.add_theme_color_override("font_outline_color",Color(.025,.034,.047,.92))
	var field:=Control.new();field.name="GameplayHUD";root.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for item:Control in [game.objective,game.optional_routine,game.notice,cross,rail]:item.reparent(field,false)
	root.move_child(field,0)
	game.subtitle.add_theme_color_override("font_color",Color("fff1d9"))
	var box:=StyleBoxFlat.new();box.bg_color=Color(.035,.056,.073,.96);box.border_color=Color("dfaf7d");box.border_width_top=2
	box.content_margin_left=26;box.content_margin_right=26;box.content_margin_top=20;box.content_margin_bottom=20
	game.pause_panel.add_theme_stylebox_override("panel",box)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;heading.add_theme_font_size_override("font_size",29)
	chapter.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;chapter.add_theme_font_size_override("font_size",16);chapter.add_theme_color_override("font_color",Color("acbfcc"))
	pause_rows.move_child(chapter,1);pause_rows.add_theme_constant_override("separation",4)
	var resume:Button
	for child in pause_rows.get_children():
		if not child is Button:continue
		if not resume:resume=child
		child.alignment=HORIZONTAL_ALIGNMENT_LEFT;child.custom_minimum_size.y=36
		for state:String in ["normal","hover","pressed","focus"]:
			var skin:=StyleBoxFlat.new();skin.bg_color=Color(0,0,0,0) if state=="normal" else Color(.12,.17,.21,.92);skin.border_width_left=2;skin.border_color=Color.TRANSPARENT if state=="normal" else Color("dfaf7d")
			skin.content_margin_left=12;skin.content_margin_right=12;skin.content_margin_top=3;skin.content_margin_bottom=3
			child.add_theme_stylebox_override(state,skin)
	# Visibility changes also cover return from graphics and control settings.
	game.pause_panel.visibility_changed.connect(func():
		if game.pause_panel.visible:focus_resume.call_deferred(resume))
	return field

static func focus_resume(resume:Button)->void:
	if is_instance_valid(resume) and resume.is_visible_in_tree():resume.grab_focus()
