extends Node3D
## Presentation of the crew's independent convoy. The mission places the root
## on the ground, -Z forward. No player physics/controls/camera or per-frame AI.
const BODY := preload("res://assets/nr700_body_stage20.glb")
const SKI_L := preload("res://assets/nr700_ski_l_stage20.glb")
const SKI_R := preload("res://assets/nr700_ski_r_stage20.glb")
const BAR := preload("res://assets/nr700_bar_stage20.glb")
const TREAD := preload("res://assets/nr700_tread_stage20.glb")
const PULK := preload("res://assets/rescue_pulk25.glb")
const SUSPENSION := preload("res://vehicles/vehicle_suspension_visual.gd")
const ENGINE := preload("res://audio/engine.wav")
const R := 0.176
const SPAN := 1.05
const ARC := PI * R
const BELT := 2. * SPAN + 2. * ARC
const PADS := 48
const PATIENT := Vector3(0,.334,3.47)
var chassis: Node3D
var pulk: Node3D
var track: MultiMeshInstance3D
var lamp: SpotLight3D
var engine_audio: AudioStreamPlayer3D
var lens: StandardMaterial3D
var lights := false
var engine := false
var idle_requested := false
var belt_phase := 0.
var previous_phase := -1.
var speed := 0.

func _ready() -> void:
	chassis=Node3D.new();chassis.name="NR700_visual_only";chassis.position.y=.55;chassis.rotation.y=PI;add_child(chassis)
	var body := part(BODY,"SharedBody",Vector3(0,-.55,0))
	var left := part(SKI_L,"SharedSkiL",Vector3(-.42,-.364,.73))
	var right := part(SKI_R,"SharedSkiR",Vector3(.42,-.364,.73))
	part(BAR,"Handlebar",Vector3(0,.49,.33))
	var arms := SUSPENSION.new();arms.name="SharedFrontSuspension";chassis.add_child(arms);arms.update_from_skis(left,right,true)
	var src := TREAD.instantiate()
	var src_mesh := first_mesh(src)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=src_mesh.mesh;mm.instance_count=PADS;src.free()
	track=MultiMeshInstance3D.new();track.name="TrackLinks";track.multimesh=mm;track.position.y=-.55;chassis.add_child(track)
	pulk=PULK.instantiate();pulk.name="RK25_Pulk";add_child(pulk)
	var optical:=first_mesh(body)
	for i in optical.mesh.get_surface_count():
		var mat:=optical.get_active_material(i) as StandardMaterial3D
		if mat!=null and "clear optic" in mat.resource_name.to_lower():
			lens=mat.duplicate() as StandardMaterial3D;lens.emission=Color(.84,.92,1.);lens.emission_energy_multiplier=2.2
			optical.set_surface_override_material(i,lens);break
	lamp=SpotLight3D.new();lamp.name="CrewHeadlamp";lamp.position=Vector3(0,.69,-1.34);lamp.rotation.x=-.072
	lamp.light_color=Color(.86,.92,1.);lamp.light_energy=3.7;lamp.spot_range=36.;lamp.spot_angle=28.;lamp.spot_attenuation=1.6;lamp.shadow_enabled=false;add_child(lamp)
	engine_audio=AudioStreamPlayer3D.new();engine_audio.name="ConvoyEngine";engine_audio.stream=ENGINE
	# Existing mono loop only. Loop settings are instance-local, not mutations of
	# the shared player-vehicle stream resource.
	if not ENGINE.loop_mode==AudioStreamWAV.LOOP_FORWARD:
		var loop:=ENGINE.duplicate() as AudioStreamWAV
		loop.loop_mode=AudioStreamWAV.LOOP_FORWARD;loop.loop_end=roundi(loop.get_length()*loop.mix_rate);engine_audio.stream=loop
	engine_audio.position=Vector3(0,.67,-.64);engine_audio.max_distance=98.;engine_audio.unit_size=3.2;engine_audio.volume_db=-20.;add_child(engine_audio)
	set_lights(lights);update_track();sync_audio()

func part(packed:PackedScene,label:String,offset:Vector3)->Node3D:
	var n:=packed.instantiate() as Node3D;n.name=label;n.position=offset;chassis.add_child(n);return n

func first_mesh(n:Node)->MeshInstance3D:
	if n is MeshInstance3D:return n as MeshInstance3D
	for child in n.get_children():
		var m:=first_mesh(child)
		if m!=null:return m
	return null

func seat_world(index:int)->Transform3D:
	# Return pelvis contact, not feet. The legacy NR700 +Z model is rotated;
	# returned basis uses the convoy's -Z convention in both seats.
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(0,.885,.28) if index==0 else Vector3(0,.87,.82))

func patient_world()->Transform3D:
	# Centre of upper mattress, head to -Z and boots to +Z.
	return global_transform * Transform3D(Basis.IDENTITY,PATIENT)

func set_lights(on:bool)->void:
	lights=on
	if is_instance_valid(lamp):lamp.visible=on
	if lens!=null:lens.emission_enabled=on

func set_engine(on:bool)->void:
	idle_requested=on;sync_audio()

func set_travel(speed_mps:float,dt:float)->void:
	# Signed ground speed, driven by mission motion even during departure.
	if not is_finite(speed_mps) or not is_finite(dt):return
	speed=clampf(speed_mps,-20.,20.)
	belt_phase=fposmod(belt_phase+speed*clampf(dt,0.,.20),BELT);update_track();sync_audio()

func sync_audio()->void:
	engine=idle_requested or absf(speed)>.08
	if not is_instance_valid(engine_audio):return
	if not engine or not is_visible_in_tree():
		if engine_audio.playing:engine_audio.stop()
		return
	engine_audio.pitch_scale=lerpf(.72,1.24,clampf(absf(speed)/9.,0.,1.))
	engine_audio.volume_db=lerpf(-23.,-14.,clampf(absf(speed)/9.,0.,1.))
	if not engine_audio.playing:engine_audio.play()

func _notification(what:int)->void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and is_instance_valid(engine_audio):sync_audio()

static func track_pose(d:float)->Transform3D:
	d=fposmod(d,BELT)
	var y:=.22-R;var z:=-1.15+d;var angle:=0.
	if d>=SPAN and d<SPAN+ARC:
		var t:=(d-SPAN)/R-PI*.5;y=.22+R*sin(t);z=-.1+R*cos(t);angle=-(t+PI*.5)
	elif d>=SPAN+ARC and d<2.*SPAN+ARC:
		y=.22+R;z=-.1-(d-SPAN-ARC);angle=PI
	elif d>=2.*SPAN+ARC:
		var t:=(d-2.*SPAN-ARC)/R+PI*.5;y=.22+R*sin(t);z=-1.15+R*cos(t);angle=-(t+PI*.5)
	return Transform3D(Basis(Vector3.RIGHT,angle),Vector3(0,y,z))

func update_track()->void:
	if not is_instance_valid(track) or absf(previous_phase-belt_phase)<.00025:return
	previous_phase=belt_phase
	for i in PADS:track.multimesh.set_instance_transform(i,track_pose(float(i)/PADS*BELT+belt_phase))
