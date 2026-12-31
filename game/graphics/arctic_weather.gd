extends Node3D
class_name ArcticWeather
# Fictional outpost at 68.5 N, late December. Narrative milestones rather
# than making a player wait for astronomical real time during the prototype.
const CLOCK_MINUTES:=[432,440,445,455,460,475,1050]
const SKY_TOP:=["0b1528","0c192c","101e30","15283d","1a2e43","223a50","07111c"]
const SKY_RIM:=["28394d","2a3c50","2c4155","334a60","3d566d","50657a","172938"]
const SKY_CLOUD:=["172333","1b2939","1d2c3b","233345","2a3c4d","3a4b5c","101d29"]
# Snowfall, horizontal wind, distance haze and cloud cover for each air mass.
# Fronts follow the story's direction but keep moving while the player lingers.
enum Front { CLEAR, TWILIGHT, OVERCAST, LIGHT_SNOW, SNOW, HEAVY_SNOW, DRIFT, BLIZZARD, FOG, CLEARING }
const FRONTS:=[
	Vector4(.00,.17,.80,.12),Vector4(.05,.27,1.00,.60),
	Vector4(.10,.36,1.14,.91),Vector4(.32,.33,1.13,.61),
	Vector4(.59,.51,1.42,.70),Vector4(.89,.73,1.78,.91),
	Vector4(.24,.84,1.67,.66),Vector4(.98,.96,2.33,.96),
	Vector4(.05,.18,2.52,.72),Vector4(.08,.26,.92,.29)]
const ROUTES:=[
	[Front.LIGHT_SNOW,Front.TWILIGHT,Front.OVERCAST],
	[Front.LIGHT_SNOW,Front.OVERCAST,Front.FOG],
	[Front.SNOW,Front.DRIFT,Front.HEAVY_SNOW],
	[Front.SNOW,Front.HEAVY_SNOW,Front.DRIFT],
	[Front.HEAVY_SNOW,Front.DRIFT,Front.BLIZZARD,Front.SNOW],
	[Front.SNOW,Front.FOG,Front.CLEARING,Front.LIGHT_SNOW],
	[Front.CLEAR,Front.CLEARING]]
const FRONT_SECONDS:=[103.,97.,89.,83.,79.,111.,137.]
# Lights are physical sources; no exposure filter, no new shadow-casting lights.
const BASE_LIGHT:=[.11,.12,.15,.17,.19,.22,.059]
const BASE_AMBIENT:=[.47,.485,.505,.53,.555,.585,.385]
var world:Node
var phase:=0
var phase_elapsed:=0.
var age:=0.
var last_sky_update:=-999.
var next_weather_tick:=0.
var light_tick:=0.
var snowfall:=.28
var wind_strength:=.32
var fog_multiplier:=1.15
var wind_direction:=Vector2.RIGHT
var cloud_cover:=.6
var cloud_offset:=Vector2.ZERO
var weather_state:=Front.LIGHT_SNOW
var flake_material:ShaderMaterial
var drift:CPUParticles3D
var snow:CPUParticles3D
var dust:CPUParticles3D
var breath:CPUParticles3D
var steam:CPUParticles3D
var breath_timer:=0.
var breath_pulse:=0.
var steam_on:=false
var quality:=0
var sky_variant:=""
var panorama:PanoramaSkyMaterial
var headless:=false
func setup(w:Node)->void:
	world=w;headless=DisplayServer.get_name().to_lower()=="headless" or "--weather-static" in OS.get_cmdline_user_args()
	flake_material=ShaderMaterial.new()
	flake_material.shader=preload("res://graphics/weather_snowflake.gdshader")
	var flake:=QuadMesh.new();flake.size=Vector2(.024,.024);flake.material=flake_material
	var powder:=QuadMesh.new();powder.size=Vector2(.10,.10);powder.material=particle_material(Color(.76,.80,.85,.36),true)
	var vapor:=QuadMesh.new();vapor.size=Vector2(.13,.13);vapor.material=particle_material(Color(.72,.76,.80,.23),true)
	snow=make_particles("AirborneSnow",flake,140,4.5,Vector3(0,-1.,0),.7,1.4,Vector3(.1,-.38,0))
	snow.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX;snow.emission_box_extents=Vector3(9,4,9);snow.local_coords=false
	dust=make_particles("TrackSnowPowder",powder,28,.8,Vector3(0,.35,-1),.7,1.8,Vector3(0,-1.05,0));dust.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX;dust.emission_box_extents=Vector3(.34,.06,.12)
	world.sled.add_child(dust);dust.position=Vector3(0,-.10,-1.15)
	breath=make_particles("ColdBreath",vapor,10,.75,Vector3(0,.19,-1),.22,.55,Vector3(0,.12,0));breath.one_shot=false
	steam=make_particles("CoffeeSteam",vapor,12,1.4,Vector3.UP,.13,.28,Vector3(.045,.03,0));world.objects.mug.add_child(steam);steam.position=Vector3(0,.125,0)
	# Separate low, fast lane for ground drift; off during calm weather and indoors.
	var grain:=QuadMesh.new();grain.size=Vector2(.035,.013);grain.material=flake_material
	drift=make_particles("GroundDrift",grain,28,1.4,Vector3.RIGHT,1.2,2.4,Vector3(0,-.12,0))
	drift.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX;drift.emission_box_extents=Vector3(3.2,.15,3.2);drift.spread=8.
	add_child(drift);add_child(snow);add_child(breath)
	if headless:
		for effect in [snow,drift,dust,breath,steam]:effect.visible=false
	apply_phase(0,true)
func particle_material(c:Color,soft:bool)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.albedo_color=c;m.vertex_color_use_as_albedo=true;m.roughness=1.;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if soft:m.albedo_texture=load("res://graphics/textures/stage05_vapor.png")
	return m
func make_particles(n:String,mesh:Mesh,count:int,life:float,dir:Vector3,v0:float,v1:float,g:Vector3)->CPUParticles3D:
	var p:=CPUParticles3D.new();p.name=n;p.mesh=mesh;p.amount=count;p.lifetime=life;p.direction=dir.normalized();p.spread=24.;p.initial_velocity_min=v0;p.initial_velocity_max=v1;p.gravity=g;p.scale_amount_min=.65;p.scale_amount_max=1.35;p.emitting=false;p.local_coords=false;p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gradient:=Gradient.new();gradient.set_color(0,Color(1,1,1,.85));gradient.set_color(1,Color(1,1,1,0));p.color_ramp=gradient
	return p
func set_quality(q:int)->void:
	if quality==q and snow!=null:return
	quality=clampi(q,0,3)
	if snow==null:return
	snow.amount=[140,230,420,650][quality];dust.amount=[28,40,65,90][quality];breath.amount=[10,13,16,20][quality];steam.amount=[12,15,20,25][quality];drift.amount=[28,40,52,68][quality]
func phase_for(state,gear,riding:bool)->int:
	if gear.returned:return 6
	if gear.arrived:return 5
	if riding:return 4
	if state.support_requested:return 3
	if state.call_emitted:return 2
	if state.bed>=4:return 1
	return 0
func clock_text()->String:
	var m:int=CLOCK_MINUTES[phase]+mini(4,int(phase_elapsed/120.))
	return "%02d:%02d"%[m/60,m%60]
func apply_phase(p:int,force:bool=false)->void:
	p=clampi(p,0,6)
	if phase==p and not force:return
	phase=p;phase_elapsed=0.
	if force:update_environment(0.,true)
	refresh_sky()
func refresh_sky()->void:
	if not is_instance_valid(world.sky_shader):return
	var m:ShaderMaterial=world.sky_shader
	m.set_shader_parameter("zenith",Color("#"+SKY_TOP[phase]));m.set_shader_parameter("horizon",Color("#"+SKY_RIM[phase]));m.set_shader_parameter("earth",Color("#192430" if phase<5 else "#273849" if phase==5 else "#101922"));m.set_shader_parameter("cloud_tint",Color("#"+SKY_CLOUD[phase]))
	m.set_shader_parameter("sun_disc",0.0)
	var actual_cover:float=clampf(cloud_cover+float(world.visual_profile.values.cloud)-.48,0.,1.)
	m.set_shader_parameter("cloud_cover",actual_cover)
	m.set_shader_parameter("aurora_strength",.90 if phase==6 else 0.)
	m.set_shader_parameter("cloud_offset",cloud_offset)
	var level:=0 if actual_cover<.34 else 1 if actual_cover<.68 else 2
	if RenderingServer.get_current_rendering_method()!="forward_plus" or world.visual_profile.index<2:
		var path:="res://graphics/textures/sky05/phase%d_cloud%d.jpg"%[phase,level]
		if panorama==null:panorama=PanoramaSkyMaterial.new()
		if sky_variant!=path:panorama.panorama=load(path);sky_variant=path
		if world.sky_env.sky.sky_material!=panorama:world.sky_env.sky.sky_material=panorama
		world.sky_env.sky_rotation.y=clampf(cloud_offset.x*.04,-.045,.045) if phase!=6 else 0.
	else:
		if world.sky_env.sky.sky_material!=m:world.sky_env.sky.sky_material=m
		sky_variant="shader";world.sky_env.sky_rotation.y=0.
	last_sky_update=age
func front_at(p:int,elapsed:float)->int:
	var route:Array=ROUTES[p]
	return route[int(maxf(elapsed,0.)/float(FRONT_SECONDS[p]))%route.size()]

func update_environment(dt:float,snap:bool=false)->void:
	weather_state=front_at(phase,phase_elapsed)
	var target:Vector4=FRONTS[weather_state]
	# At 4 Hz all consumers see the same prevailing direction and gust.
	var gust:=.54*sin(age*.115)+.26*sin(age*.047+1.7)+.20*sin(age*.49)
	var t:=1. if snap else 1.-exp(-.105*dt)
	snowfall=lerpf(snowfall,clampf(target.x*(1.+.09*gust),0.,1.),t)
	wind_strength=lerpf(wind_strength,clampf(target.y*(1.+.12*gust),0.,1.),t)
	fog_multiplier=lerpf(fog_multiplier,target.z,t)
	cloud_cover=lerpf(cloud_cover,target.w,t)
	var heading:=.23+.42*sin(age*.009)+.105*sin(age*.036)+.12*gust
	wind_direction=Vector2.from_angle(lerp_angle(wind_direction.angle(),heading,t))
	if dt>0.:cloud_offset+=wind_direction*(.00035+.0013*wind_strength)*dt
	var night:=phase==6
	var sky_fill:=Color(.585,.675,.79) if not night else Color(.49,.615,.70)
	world.sky_env.ambient_light_color=world.sky_env.ambient_light_color.lerp(sky_fill,t)
	world.sky_env.ambient_light_energy=lerpf(world.sky_env.ambient_light_energy,float(BASE_AMBIENT[phase])*(.94+.08*cloud_cover),t)
	world.sun.light_color=world.sun.light_color.lerp(Color(.67,.75,.9) if not night else Color(.55,.69,.87),t)
	world.sun.light_energy=lerpf(world.sun.light_energy,float(BASE_LIGHT[phase])*(1.12-.33*cloud_cover),t)
	var haze:=Color(.20,.29,.385) if not night else Color(.12,.20,.27)
	world.sky_env.fog_light_color=world.sky_env.fog_light_color.lerp(haze,t)
	world.sky_env.fog_light_energy=.51 if not night else .43
	world.sky_env.fog_density=float(world.visual_profile.values.fog)*fog_multiplier
	world.sky_env.fog_enabled=world.sky_env.fog_density>0.
	if age-last_sky_update>4.:refresh_sky()

func update_particles(focus:Vector3,camera:Camera3D,state,riding:bool,inside:bool)->void:
	var wind:=Vector3(wind_direction.x,0,wind_direction.y)
	# Spawn upwind of the lens so arriving flakes cross the actual headlight beam.
	# In the house the field stays outside the panoramic facade. The material's
	# shelter exclusion also covers old particles on approaching the house.
	snow.global_position=Vector3(0,3.8,8.5) if inside else focus+Vector3.UP*2.65-wind*(2.*wind_strength)
	snow.emission_box_extents=Vector3(8.5,3.2,5.) if inside else Vector3(8.5,3.6,8.5)
	snow.direction=(wind*(.19+1.32*wind_strength)+Vector3.DOWN).normalized()
	snow.gravity=wind*(.11+.53*wind_strength)+Vector3.DOWN*.49
	snow.initial_velocity_min=.64+wind_strength*.65;snow.initial_velocity_max=1.2+wind_strength*1.35
	snow.speed_scale=.85+wind_strength*.35
	flake_material.set_shader_parameter("density",clampf(.20+.80*snowfall,0.,1.))
	snow.emitting=snowfall>.035
	var blowing:=wind_strength>.65 and not inside
	drift.emitting=blowing
	if blowing:
		var ground:float=world.surface.height_at(focus.x,focus.z)
		drift.global_position=Vector3(focus.x,ground+.34,focus.z)-wind*2.
		drift.direction=(wind+Vector3.UP*.075).normalized()
		drift.gravity=wind*(1.+1.2*wind_strength)+Vector3.DOWN*.42
	dust.emitting=riding and absf(world.sled.speed_ms)>1.8
	dust.initial_velocity_max=1.+absf(world.sled.speed_ms)*.13
	dust.gravity=wind*(.3*wind_strength)+Vector3.DOWN*1.05
	steam.emitting=state.coffee_level>.01 and state.brew_progress>.3
	breath.gravity=Vector3.UP*.12+wind*(0.0 if inside else .32*wind_strength)
	breath.global_transform=Transform3D(camera.global_basis,camera.global_position-camera.global_basis.z*.17+Vector3.DOWN*.12)
func tick(dt:float,state,gear,riding:bool,camera:Camera3D,inside:bool)->void:
	age+=dt;phase_elapsed+=dt;var p:=phase_for(state,gear,riding)
	if p!=phase:apply_phase(p)
	light_tick+=dt
	if light_tick>=.25:
		update_environment(light_tick);light_tick=0.
	set_quality(world.visual_profile.index)
	if headless:return
	next_weather_tick-=dt
	if next_weather_tick<=0.:
		next_weather_tick=.25
		update_particles(camera.global_position,camera,state,riding,inside)
	breath_timer+=dt
	if breath_timer>3.7:breath_timer=0.;breath_pulse=.38
	breath_pulse=maxf(0.,breath_pulse-dt)
	breath.emitting=not inside and breath_pulse>0.

# Preserve the actual narrative weather clock (old saves derive the expected phase).
func snapshot_timing()->Dictionary:
	return {"version":2,"cover":cloud_cover,"bearing":wind_direction.angle(),"offset_x":cloud_offset.x,"offset_z":cloud_offset.y,"phase":phase,"age":age,"phase_elapsed":phase_elapsed,"snowfall":snowfall,"wind":wind_strength,"fog":fog_multiplier}
func restore_timing(d:Dictionary,expected:int)->void:
	apply_phase(expected,true)
	var version:=int(d.get("version",0))
	if version not in [1,2] or int(d.get("phase",-1))!=expected:return
	for k in ["age","phase_elapsed","snowfall","wind","fog"]:
		if not (d.get(k) is float or d.get(k) is int) or not is_finite(float(d[k])):return
	if version==2:
		for k in ["cover","bearing","offset_x","offset_z"]:
			if not (d.get(k) is float or d.get(k) is int) or not is_finite(float(d[k])):return
	age=clampf(float(d.age),0.,604800.);phase_elapsed=clampf(float(d.phase_elapsed),0.,86400.)
	snowfall=clampf(float(d.snowfall),0.,1.);wind_strength=clampf(float(d.wind),0.,1.);fog_multiplier=clampf(float(d.fog),.3,3.)
	weather_state=front_at(phase,phase_elapsed)
	if version==2:
		cloud_cover=clampf(d.cover,0.,1.)
		wind_direction=Vector2.from_angle(wrapf(d.bearing,-PI,PI))
		cloud_offset=Vector2(clampf(d.offset_x,-2048.,2048.),clampf(d.offset_z,-2048.,2048.))
	else:
		cloud_cover=FRONTS[weather_state].w
		cloud_offset=wind_direction*age*.0007
	world.sky_env.fog_density=float(world.visual_profile.values.fog)*fog_multiplier
	refresh_sky()
