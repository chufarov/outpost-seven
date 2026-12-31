extends SceneTree
# CLI precedence against saved settings, without touching normal user profile.
var fail:=0
var count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	count+=1
	if not ok:fail+=1;push_error("FAIL "+label)
	else:print("PASS ",label)
func run()->void:
	var path:="user://stage28_video_flags_qa.cfg"
	var saved:=OutpostVisualProfiles.new()
	saved.choose(3);saved.fps_limit=0;saved.vsync=true;saved.video_mode=DisplayServer.WINDOW_MODE_FULLSCREEN;saved.video_size=Vector2i(1920,1080);saved.save_file(path)
	var p:=OutpostVisualProfiles.new()
	p.load_file(path)
	check(p.index==3 and p.fps_limit==0 and p.vsync,"prior saved profile and unlimited FPS load")
	p.apply_launch_video_flags(PackedStringArray(["--fps-limit=30","--vsync=off","--windowed-launch","--window-size=960x540"]))
	check(p.fps_limit==30 and not p.vsync,"native launcher FPS and VSync override")
	check(p.index==3,"launch flags leave chosen graphical preset unchanged")
	check(p.video_size==Vector2i(960,540) and p.video_mode==DisplayServer.WINDOW_MODE_WINDOWED and not p.video_border,"native launcher overrides saved full screen")
	var untouched:=OutpostVisualProfiles.new();untouched.load_file(path)
	check(untouched.fps_limit==0 and untouched.vsync and untouched.video_mode==DisplayServer.WINDOW_MODE_FULLSCREEN and untouched.video_size==Vector2i(1920,1080),"saved preferences unchanged until explicit save")
	p.apply_launch_video_flags(PackedStringArray(["--max-fps=60"]))
	check(p.fps_limit==60,"equals form")
	p.apply_launch_video_flags(PackedStringArray(["--max-fps","bogus"]))
	check(p.fps_limit==60,"invalid flag ignored")
	p.apply_launch_video_flags(PackedStringArray(["--max-fps","-1"]))
	check(p.fps_limit==60,"negative FPS rejected")
	p.apply_launch_video_flags(PackedStringArray(["--window-size=200x100"]))
	check(p.video_size==Vector2i(960,540),"invalid tiny window rejected")
	p.apply_launch_video_flags(PackedStringArray(["--max-fps","0"]))
	check(p.fps_limit==0,"explicit unlimited FPS")
	p.apply_launch_video_flags(PackedStringArray([]))
	check(p.fps_limit==0 and not p.vsync,"otherwise preserve selected preferences")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("STAGE28_LAUNCH_VIDEO ",count-fail,"/",count)
	quit(fail)
