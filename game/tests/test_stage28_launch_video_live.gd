extends SceneTree
# Run with actual graphical display and --max-fps 30 --disable-vsync.
func _initialize()->void:call_deferred("run")
func run()->void:
	if DisplayServer.get_name().to_lower()=="headless":
		push_error("A graphical display is required");quit(2);return
	var p:=OutpostVisualProfiles.new();p.fps_limit=0;p.vsync=true;p.video_size=Vector2i(1280,720);p.video_mode=DisplayServer.WINDOW_MODE_FULLSCREEN
	p.initial_video()
	await process_frame
	await RenderingServer.frame_post_draw
	var actual_fps:=Engine.max_fps
	var actual_vsync:=DisplayServer.window_get_vsync_mode()
	var ok:=actual_fps==30 and actual_vsync==DisplayServer.VSYNC_DISABLED and p.fps_limit==30 and not p.vsync and p.video_size==Vector2i(960,540) and DisplayServer.window_get_size()==Vector2i(960,540) and DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED
	print("STAGE28_LIVE_LAUNCH ",1 if ok else 0,"/1 cap=",actual_fps," vsync=",actual_vsync," size=",DisplayServer.window_get_size()," mode=",DisplayServer.window_get_mode()," frame_drawn=true")
	quit(0 if ok else 1)
