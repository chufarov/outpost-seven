extends SceneTree
# One process, same .31 scene and exact shader sources from both packs,
# actual rendered frames at 960x540. Never represent software CPU time as PC FPS.
const SHADER="res://graphics/forest_wind.gdshader"
const MEASURE=16
var candidate_pack:=""
var selected:=""
func _initialize()->void: call_deferred("run")
func median(a:Array)->float: return (a[MEASURE/2-1]+a[MEASURE/2])*.5
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--candidate-pack="):candidate_pack=a.trim_prefix("--candidate-pack=")
		if a.begins_with("--case="):selected=a.trim_prefix("--case=")
	assert(not candidate_pack.is_empty())
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mat:ShaderMaterial=g.cabin.forest_wind
	var before:=FileAccess.get_file_as_string(SHADER)
	assert(before.sha256_text()=="0abc423eff1567545174efca9bc0e4d6eb0061e18fc9629b224edde74961b5b8")
	assert(ProjectSettings.load_resource_pack(candidate_pack,true))
	var after:=FileAccess.get_file_as_string(SHADER)
	assert(after.sha256_text()=="6cbbeba4ee889b7ef7f2a558e9bdd12eb309386a8d7d9fb2d99e71d369ab1363")
	var old_shader:=Shader.new();old_shader.code=before
	var new_shader:=Shader.new();new_shader.code=after
	var atlas:Texture2D=mat.get_shader_parameter("needle_atlas")
	var p:Vector3=g.cabin.surface.position_at(76.);var q:Vector3=g.cabin.surface.position_at(111.)
	var views:Array=[["cabin",Vector3(13,0,16),Vector3(-8,2,-1)],["road",p,q+Vector3.UP*1.6]]
	for idx in [0,3]:
		g.cabin.visual_profile.choose(idx);g.cabin.apply_visual_settings()
		for phase in ([4,5] if idx==0 else [4]):
			g.cabin.weather.apply_phase(phase,true)
			for v in views:
				var name:String=v[0]+"_p%d_q%d"%[phase,idx]
				if not selected.is_empty() and name!=selected:continue
				var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
				g.player.position=pos;g.player.aim_at(v[2]);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
				await process_frame
				for i in 8:await RenderingServer.frame_post_draw
				for rep in 4:
					var tag:String=["A","B","B","A"][rep]
					mat.shader=new_shader if tag=="B" else old_shader
					mat.set_shader_parameter("needle_atlas",atlas)
					mat.set_shader_parameter("wind_strength",0.)
					mat.set_shader_parameter("wind_direction",g.cabin.weather.wind_direction)
					for i in 7:await RenderingServer.frame_post_draw
					var ms:Array[float]=[];var draws:Array[int]=[];var prim:Array[int]=[]
					var begin:=Time.get_ticks_usec()
					for k in MEASURE:
						await RenderingServer.frame_post_draw
						var now:=Time.get_ticks_usec();ms.append(float(now-begin)*.001);begin=now
						draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
						prim.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
					ms.sort();draws.sort();prim.sort()
					print("STAGE32_ABBA ",name," ",tag," ",rep," ",JSON.stringify({"p50_ms":median(ms),"p95_ms":ms[MEASURE-1],"draws_p50":draws[MEASURE/2],"primitives_p50":prim[MEASURE/2],"frames":MEASURE}))
	await g.shutdown(0)
