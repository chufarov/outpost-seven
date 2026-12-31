extends RefCounted
class_name OutpostVisualProfiles
const FILE:="user://graphics.cfg"
const NAMES:=["Экономный","Сбалансированный","Высокий","Ultra"]
const PRESETS=[
	{"forest":20.,"shadow":32.,"fog":.0032,"cloud":.48,"exposure":.89,"msaa":0,"local":false,"far":1250.,"render_scale":1.},
	{"forest":32.,"shadow":52.,"fog":.0032,"cloud":.48,"exposure":.89,"msaa":1,"local":true,"far":1400.,"render_scale":1.},
	{"forest":46.,"shadow":83.,"fog":.0036,"cloud":.50,"exposure":.89,"msaa":2,"local":true,"far":1600.,"render_scale":1.},
	{"forest":65.,"shadow":125.,"fog":.0036,"cloud":.50,"exposure":.89,"msaa":3,"local":true,"far":1800.,"render_scale":1.}
]
var index:=0
var values:Dictionary=PRESETS[0].duplicate()
var fps_limit:=0
var vsync:=true
var video_size:=Vector2i.ZERO
var video_mode:=DisplayServer.WINDOW_MODE_WINDOWED
var video_border:=false
func choose(i:int)->void:
	index=clampi(i,0,NAMES.size()-1);values=PRESETS[index].duplicate()
func load_file(path:String=FILE)->void:
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return
	choose(int(cfg.get_value("graphics","profile",0)))
	for k in values:
		var v=cfg.get_value("graphics",k,values[k])
		if k=="local":values[k]=bool(v);continue
		if not (v is float or v is int) or not is_finite(float(v)):continue
		match k:
			"forest":values[k]=clampf(float(v),15.,75.)
			"shadow":values[k]=clampf(float(v),24.,150.)
			"fog":values[k]=clampf(float(v),0.,.008)
			"cloud":values[k]=clampf(float(v),0.,1.)
			"exposure":values[k]=clampf(float(v),.65,1.35)
			"msaa":values[k]=clampi(int(v),0,3)
			"far":values[k]=clampf(float(v),900.,2000.)
			"render_scale":values[k]=clampf(float(v),.65,1.)
	fps_limit=clampi(int(cfg.get_value("graphics","fps",0)),0,144);vsync=bool(cfg.get_value("graphics","vsync",true))
	var sz=cfg.get_value("video","size",Vector2i.ZERO);if sz is Vector2i and sz.x>=640 and sz.y>=360:video_size=sz
	video_mode=DisplayServer.WINDOW_MODE_FULLSCREEN if int(cfg.get_value("video","mode",0))==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_WINDOWED;video_border=bool(cfg.get_value("video","border",false))
func save_file(path:String=FILE)->void:
	var cfg:=ConfigFile.new();cfg.set_value("graphics","profile",index);cfg.set_value("graphics","fps",fps_limit);cfg.set_value("graphics","vsync",vsync)
	for k in values:cfg.set_value("graphics",k,values[k])
	cfg.set_value("video","size",video_size);cfg.set_value("video","mode",video_mode);cfg.set_value("video","border",video_border)
	cfg.save(path)

# Godot 4.8 consumes engine flags before OS.get_cmdline_args(). Explicit
# user-side flags keep safe launch settings through title -> world transition.
# They are session-only unless the player deliberately saves the settings menu.
func apply_launch_video_flags(args:PackedStringArray)->void:
	for i in range(args.size()):
		var arg:=args[i]
		var value:=""
		if arg=="--max-fps" and i+1<args.size():
			value=args[i+1]
		elif arg.begins_with("--max-fps="):
			value=arg.trim_prefix("--max-fps=")
		elif arg.begins_with("--fps-limit="):
			value=arg.trim_prefix("--fps-limit=")
		if value.is_valid_int() and int(value)>=0:
			fps_limit=clampi(int(value),0,1000)
		if arg=="--disable-vsync" or arg=="--vsync=off":vsync=false
		if arg=="--windowed-launch":
			video_mode=DisplayServer.WINDOW_MODE_WINDOWED
			video_border=false
		if arg.begins_with("--window-size="):
			var parts:=arg.trim_prefix("--window-size=").split("x")
			if parts.size()==2 and parts[0].is_valid_int() and parts[1].is_valid_int():
				var wanted:=Vector2i(int(parts[0]),int(parts[1]))
				if wanted.x>=640 and wanted.y>=360 and wanted.x<=7680 and wanted.y<=4320:video_size=wanted

func initial_video()->void:
	if DisplayServer.get_name().to_lower()=="headless":return
	# Engine has already applied a positive --max-fps even if the argument was consumed.
	if Engine.max_fps>0:fps_limit=Engine.max_fps
	var launch_args:=OS.get_cmdline_args()+OS.get_cmdline_user_args()
	apply_launch_video_flags(launch_args)
	Engine.max_fps=fps_limit;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if video_size==Vector2i.ZERO:return

	var screen:=DisplayServer.screen_get_size();var size:=Vector2i(mini(video_size.x,screen.x),mini(video_size.y,screen.y))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED);DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS,video_border);DisplayServer.window_set_size(size);DisplayServer.window_set_mode(video_mode)
