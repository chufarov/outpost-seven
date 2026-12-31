extends Node3D
class_name CabinWorld
var detail_high:=false
var stage06_hand_preview:bool = "--stage06-hand" in OS.get_cmdline_user_args()
var stage09_hand_preview:bool = "--stage09-hand" in OS.get_cmdline_user_args() or (not stage06_hand_preview and not "--legacy-character" in OS.get_cmdline_user_args())
func right_hand_preview()->bool:return stage06_hand_preview or stage09_hand_preview
func right_hand_asset()->String:return ("winter_right_view_stage09" if "--legacy-character" in OS.get_cmdline_user_args() else "winter_right_view_stage15") if stage09_hand_preview else ("winter_right_view" if stage06_hand_preview else "gear_glove_1")
var visual_profile:=OutpostVisualProfiles.new()
var household_world:CabinHouseholdWorld
var material_upgrade:=WinterMaterialUpgrade.new()
var sun:DirectionalLight3D
var sky_shader:ShaderMaterial
var key_lights:Array[SpotLight3D]=[]
# The bulbs drive the bounced light and the visible diffuser on the same circuit.
var pendant_bounces:Array[OmniLight3D]=[]
var pendant_emitters:Dictionary={}
var bedside_emitters:Dictionary={}
var shell_lens:ShaderMaterial
var weather:ArcticWeather
var room_reflection:ReflectionProbe
var bedside_light:OmniLight3D
var dash_snow_visual:Node3D
var switch_visual:Node3D
var zone_switches:Dictionary={}
var sink_stream:MeshInstance3D
var coffee_original_material:Material
var clear_water_material:StandardMaterial3D
var shadow_atlas_size:=0
var shadow_atlas_16:=true
var surface:=ValleySurface.new()
# Three shared material resources, cached world sector bounds, no per-frame mesh scan.
var land_snow_materials:Array[ShaderMaterial]=[]
var land_snow_sectors:Array[Dictionary]=[]
var land_snow_elapsed:=0.
var land_snow_center:=Vector3.INF
var land_snow_profile:=-1

var sled:OutpostSnowmobile
var tracks:SnowTrackStore
var footprints:SnowFootprints
var forest_groups:Array[Dictionary]=[]
var forest_meshes:Array[Mesh]=[]
var forest_refresh:=0.0
var forest_wind:ShaderMaterial
var forest_far:ShaderMaterial
var forest_instances:Array[Dictionary]=[]
var forest_buckets:Dictionary={}
var forest_last_position:=Vector3.INF
const FOREST_VARIANTS:=8
const FOREST_HEIGHTS:=[8.7,5.4,10.1,7.7,8.3,9.,4.25,7.15]
var gear_initial:Dictionary={}
var objects:Dictionary={}
var targets:Dictionary={}
var porch:SpotLight3D
var sky_env:Environment
var warm_lights:Array[OmniLight3D]=[]
var cup_liquid:Node3D
var grounds_visual:Node3D
var spoon_visual:Node3D
var jug_water_visual:Node3D
var floor_body:StaticBody3D
func asset(name:String,pos:Vector3,parent:Node=null)->Node3D:
	var packed:=load("res://assets/"+name+".glb") as PackedScene
	assert(packed!=null,"Missing Blender asset: "+name)
	var n:=packed.instantiate() as Node3D
	n.name=name
	(parent if parent!=null else self).add_child(n);n.position=pos;return n
# Fixed frame for the original inward-opening leaf. Touch targets stay on the
# leaf; no sill collider or collision shape spanning the open passage.
func fit_entry_frame(shell:Node3D)->void:
	var frame:=asset("stage24_entry_frame",Vector3.ZERO)
	var lining:=find_mesh(frame)
	var siding:=find_mesh(shell)
	var finishes:Dictionary={}
	for i in siding.mesh.get_surface_count():
		var material:=siding.get_active_material(i)
		if material!=null:finishes[material.resource_name]=material
	var matching:={"Matching pine liner":"Pine panels","Matching charcoal liner":"Charcoal vertical boards"}
	for i in lining.mesh.get_surface_count():
		var slot:=lining.get_active_material(i)
		if slot!=null and matching.has(slot.resource_name) and finishes.has(matching[slot.resource_name]):
			lining.set_surface_override_material(i,finishes[matching[slot.resource_name]])
	# Same extents as the visible structural joinery in build_stage24_entry_frame.py.
	var solid:=collider(Vector3(4.1605,2.1765,.6005),Vector3(.181,.183,1.087),frame)
	solid.name="FixedHead"
	solid=collider(Vector3(4.1605,1.0425,1.116),Vector3(.181,2.085,.054),frame)
	solid.name="FixedLatchJamb"

# The imported leaf only has an interior lever. Reuse its original metal mesh
# on the porch face, turning it over about the shaft (no inverted normals).
# Both spheres belong to the same actionable Area; the save/action ID is unchanged.
const ENTRY_INNER_GRASP:=Vector3(-.085,1.010,.811)
const ENTRY_OUTER_GRASP:=Vector3(.0805,1.010,.811)
func fit_entry_exterior(leaf:Node3D)->void:
	var inside:=leaf.find_child("Handle",true,false) as MeshInstance3D
	assert(inside!=null,"Entry GLB must contain its authored metal Handle")
	var outside:=MeshInstance3D.new();outside.name="OuterLever";outside.mesh=inside.mesh
	# Inner wood ends at -54 mm; outer metal face is +32.5 mm. The turned
	# lever root is at +52 mm before the 19.5 mm seating correction.
	outside.transform=Transform3D(Basis(Vector3.BACK,PI),Vector3(-.0195,2.020,0))*inside.transform
	leaf.add_child(outside)
	var handle:Area3D=targets.entry
	var outer_shape:=CollisionShape3D.new();outer_shape.name="PorchGripZone"
	var ball:=SphereShape3D.new();ball.radius=.105;outer_shape.shape=ball
	outer_shape.position=ENTRY_OUTER_GRASP-handle.position;handle.add_child(outer_shape)

func show_stage06_sleeve(model:Node,on:bool)->void:
	if model is MeshInstance3D and "_Sleeve" in str(model.name):model.visible=on
	for child in model.get_children():show_stage06_sleeve(child,on)
func collider(pos:Vector3,size:Vector3,parent:Node3D=null)->StaticBody3D:
	var b:=StaticBody3D.new();b.collision_layer=1;b.collision_mask=4
	(parent if parent!=null else self).add_child(b);b.position=pos
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c);return b
func target(id:String,pos:Vector3,radius:float,parent:Node3D=null)->Area3D:
	var n:=Area3D.new();n.name="Target_"+id;n.set_meta("target_id",id);n.collision_layer=2;n.collision_mask=0;n.monitorable=true;n.monitoring=false
	(parent if parent!=null else self).add_child(n);n.position=pos
	var c:=CollisionShape3D.new();var sh:=SphereShape3D.new();sh.radius=radius;c.shape=sh;n.add_child(c);targets[id]=n;return n
func item(id:String,model:String,pos:Vector3,offset:Vector3,radius:float)->Node3D:
	var n:=asset(model,pos);objects[id]=n;target(id,offset,radius,n);return n
func set_target_enabled(id:String,on:bool)->void:
	if targets.has(id):targets[id].collision_layer=2 if on else 0
func make()->void:
	# Synchronous for direct Main, QA and measurement callers.
	make_staged(Callable())

func make_staged(step:Callable)->void:
	# Nodes, physics and renderer objects must be constructed on the main thread.
	# Yield between concrete milestones only for entries from the interactive title.
	if step.is_valid():await step.call("Дом и терраса")
	var near_terrain:=asset("terrain_near_stage18",Vector3.ZERO);make_snow_collision(find_mesh(near_terrain));find_mesh(near_terrain).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # flat near snow receives all scene shadows; avoid self-shadow stripes
	var shell:=asset("cabin_shell",Vector3.ZERO);bind_shell_fixtures(shell);var gl:=asset("cabin_glass",Vector3.ZERO);var glass_mesh:=find_mesh(gl);glass_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var window_material:=glass_mesh.get_active_material(0) as BaseMaterial3D
	if window_material!=null:window_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;window_material.albedo_color=Color(.74,.87,.96,.075);window_material.roughness=.21
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		var frost:=ShaderMaterial.new();frost.shader=load("res://graphics/frosted_glass.gdshader");frost.set_shader_parameter("frost_map",load("res://graphics/textures/stage04_cloud_density.png"));glass_mesh.material_override=frost
	else:
		# Normal transparent glass with physical surface frost patches on the lower pane.
		var icefilm:=StandardMaterial3D.new();icefilm.albedo_texture=load("res://graphics/textures/stage05_window_frost.png");icefilm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;icefilm.roughness=.83;icefilm.cull_mode=BaseMaterial3D.CULL_DISABLED
		var frost_plane:=QuadMesh.new();frost_plane.size=Vector2(1.95,.36);frost_plane.material=icefilm
		for x in [-3.085,-1.025,1.025,3.085]:
			var patch:=MeshInstance3D.new();patch.name="LowerPaneFrost";patch.mesh=frost_plane;patch.position=Vector3(x,.28,2.359);patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(patch)
	asset("stage23_shell_finish",Vector3.ZERO)
	asset("cabin_furniture_stage23_storage",Vector3.ZERO).name="cabin_furniture_stage23"
	asset("stage23_drying_rack",Vector3(3.02,0.98,-1.92))
	asset("stage23_sleep_partition",Vector3(-1.374,0,-2.235));collider(Vector3(-1.374,.84,-1.655),Vector3(.072,1.68,1.16))
	# Classify the actual surface hit by Foot IK. The porch and its three
	# treads are timber too, although they are outside the cabin rectangle.
	collider(Vector3(0,-.08,0),Vector3(8.42,.16,4.82)).add_to_group(&"wood_footing")
	collider(Vector3(0,-.10,3.28),Vector3(8.65,.20,1.75)).add_to_group(&"wood_footing")
	collider(Vector3(4.92,-.10,.5),Vector3(1.50,.20,1.72)).add_to_group(&"wood_footing")
	for j in range(3):
		collider(Vector3(5.7+j*.26,-.12-j*.14,.55),Vector3(.38,.13,1.0)).add_to_group(&"wood_footing")
	collider(Vector3(-4.18,1.32,0),Vector3(.20,2.64,4.80));collider(Vector3(0,1.32,-2.36),Vector3(8.4,2.64,.20));collider(Vector3(0,1.33,2.36),Vector3(8.4,2.66,.15))
	collider(Vector3(4.18,1.32,-1.17),Vector3(.20,2.64,2.46));collider(Vector3(4.18,1.32,1.77),Vector3(.20,2.64,1.26));collider(Vector3(4.18,2.45,.6),Vector3(.20,.37,1.08))
	collider(Vector3(-2.95,.36,-1.22),Vector3(1.47,.72,2.05));collider(Vector3(-1.92,.34,-1.95),Vector3(.52,.68,.59));collider(Vector3(2.03,.47,-1.92),Vector3(4.05,.94,.73));collider(Vector3(-2.66,.75,1.37),Vector3(1.55,.09,.7));collider(Vector3(-2.64,.47,.62),Vector3(.55,.14,.52));collider(Vector3(2.69,.41,1.46),Vector3(.82,.32,.82))
	if step.is_valid():await step.call("Обстановка дома")
	item("alarm","alarm",Vector3(-1.92,.70,-1.95),Vector3(0,.08,.04),.13);item("blanket","blanket",Vector3(-2.95,.65,-.88),Vector3(0,.07,0),.33);target("sit",Vector3(-2.27,.85,-.85),.19)
	var door:=item("cabinet","cupboard_door",Vector3(.10,1.84,-1.769),Vector3(.88,.02,.05),.13)
	collider(Vector3(.49,0,0),Vector3(.99,.655,.045),door)
	var front:=item("entry","entry_door",Vector3(4.10,0,.065),Vector3(-.14,1.04,.83),.17);collider(Vector3(0,1.04,.51),Vector3(.075,2.08,1.02),front)
	fit_entry_exterior(front);fit_entry_frame(shell)
	item("mug","mug",Vector3(.43,1.55,-1.98),Vector3(0,.05,.01),.09)
	item("holder","filter_holder",Vector3(1.76,1.27,-1.86),Vector3(.148,.045,.0),.052)
	item("paper","paper_filter",Vector3(1.03,.99,-1.87),Vector3(0,.03,0),.08)
	item("spoon","spoon",Vector3(1.25,1.0,-1.60),Vector3(0,.025,.05),.065)
	item("jar","coffee_jar",Vector3(1.08,.98,-2.10),Vector3(0,.10,.03),.095)
	item("jug","jug",Vector3(2.43,.98,-1.77),Vector3(0,.08,.01),.10)
	item("brewer","brewer",Vector3(1.76,.98,-1.92),Vector3(.088,.37,.17),.048)
	target("plate",Vector3(1.76,1.095,-1.865),.10);target("holder_socket",Vector3(1.76,1.29,-1.86),.053)
	target("prep",Vector3(1.42,1.04,-1.91),.11);target("counter",Vector3(2.04,1.045,-1.67),.14)
	item("lid","reservoir_lid",Vector3(1.76,1.40,-2.03),Vector3(0,.018,.02),.09)
	item("radio_station","radio",Vector3(-2.14,.824,1.48),Vector3(-.03,.13,-.11),.14)
	item("mic","microphone",Vector3(-1.86,.825,1.47),Vector3(0,.05,-.015),.095)
	target("mic_hook",Vector3(-1.86,.89,1.47),.10);target("desk",Vector3(-2.37,.88,1.27),.16);target("sill",Vector3(-.75,.13,2.16),.15)
	item("map","map",Vector3(-2.70,.827,1.33),Vector3(0,.055,0),.17);item("postcard","postcard",Vector3(1.34,1.004,-2.06),Vector3(0,.03,0),.08)
	target("lamp",Vector3(3.96,1.30,.0),.12)
	switch_visual=asset("stage07_switch",Vector3(-1.08,1.32,-2.14));target("house_switch",Vector3(-1.08,1.32,-2.05),.10)
	target("bedside_switch",Vector3(-2.06,1.05,-2.08),.15)
	target("desk_switch",Vector3(-3.04,1.215,1.54),.15)
	zone_switches["kitchen"]=asset("stage07_switch",Vector3(2.85,1.52,-2.14));target("kitchen_switch",Vector3(2.85,1.52,-2.05),.09)
	target("chair_desk",Vector3(-2.64,.58,.68),.22);target("chair_window",Vector3(2.69,.55,1.46),.25)
	target("faucet",Vector3(3.61,1.30,-2.10),.12);target("sink",Vector3(3.61,1.05,-1.91),.19)
	sink_stream=MeshInstance3D.new();sink_stream.name="SinkWaterStream";var cm:=CylinderMesh.new();cm.top_radius=.011;cm.bottom_radius=.009;cm.height=.422;cm.radial_segments=12;sink_stream.mesh=cm
	var wm:=StandardMaterial3D.new();wm.albedo_color=Color(.70,.84,.96,.30);wm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;wm.roughness=.12;sink_stream.material_override=wm;sink_stream.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(sink_stream);sink_stream.position=Vector3(3.61,1.038,-1.93);sink_stream.visible=false
	cup_liquid=asset("coffee_level",Vector3(0,.02,0),objects.mug);cup_liquid.visible=false
	coffee_original_material=find_mesh(cup_liquid).get_active_material(0);clear_water_material=StandardMaterial3D.new();clear_water_material.albedo_color=Color(.63,.78,.9,.52);clear_water_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;clear_water_material.roughness=.18
	grounds_visual=asset("coffee_level",Vector3(0,.026,0),objects.holder);grounds_visual.scale=Vector3(1.05,1,1.05);grounds_visual.visible=false
	spoon_visual=asset("coffee_level",Vector3(0,.019,0),objects.spoon);spoon_visual.scale=Vector3(.34,1,.53);spoon_visual.visible=false
	jug_water_visual=asset("coffee_level",Vector3(0,.10,0),objects.jug);jug_water_visual.scale=Vector3(1.35,1,1.35)
	var water:=StandardMaterial3D.new();water.albedo_color=Color(.57,.74,.85,.66);water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;water.roughness=.22;find_mesh(jug_water_visual).material_override=water
	if step.is_valid():await step.call("Долина и озеро")
	var valley:=asset("valley_ground_stage18",Vector3.ZERO);terrain_colliders(valley)
	var snow_maps:={"route_distance":"res://graphics/textures/stage18_route_distance.png","snow_color":"res://assets/valley_ground_snow_albedo.png","snow_normal":"res://assets/valley_ground_snow_normal.png","packed_normal":"res://assets/valley_road_packed_normal.png","macro_map":"res://graphics/textures/stage04_cloud_density.png","rock_map":"res://graphics/textures/stage04_rock_albedo.png"}
	for shader_name in ["world_snow","world_snow_economy","world_snow_far"]:
		var material:=ShaderMaterial.new();material.shader=load("res://graphics/"+shader_name+".gdshader")
		for tag in snow_maps:
			if shader_name=="world_snow_far" and tag in ["snow_normal","packed_normal"]:continue
			material.set_shader_parameter(tag,load(snow_maps[tag]))
		land_snow_materials.append(material)
	apply_land_snow(near_terrain,land_snow_materials[0]);apply_land_snow(valley,land_snow_materials[0])
	# Former overlapping route ribbon intersected the coarse terrain. The route
	# now exists only as a feathered material on its original collision surface.
	asset("lake_ice_preview",Vector3.ZERO);var mountains:=asset("alpine_backdrop",Vector3.ZERO)
	var alpine:=ShaderMaterial.new();alpine.shader=load("res://graphics/alpine_surface.gdshader");alpine.set_shader_parameter("rock_map",load("res://graphics/textures/stage04_rock_albedo.png"));alpine.set_shader_parameter("macro_map",load("res://graphics/textures/stage04_cloud_density.png"));find_mesh(mountains).material_override=alpine
	if step.is_valid():await step.call("Лес и маршрут")
	forest();build_winter_scrub();build_markers();build_gear_display()
	if step.is_valid():await step.call("Снегоход и снаряжение")
	tracks=SnowTrackStore.new();tracks.name="TrackStore";add_child(tracks)
	footprints=SnowFootprints.new();footprints.name="BootPrintStore";add_child(footprints)
	sled=OutpostSnowmobile.new();sled.name="NR700";add_child(sled);sled.position=Vector3(10,surface.height_at(10,7)+.62,7);sled.rotation.y=.54
	dash_snow_visual=asset("stage07_dash_snow",Vector3(0,.505,.43),sled);target("dash_snow",Vector3(0,.55,.42),.13,sled);target("mount",Vector3(-.57,.14,-.38),.25,sled);target("mount_right",Vector3(.57,.14,-.38),.25,sled);target("cargo_rack",Vector3(0,.13,-1.23),.18,sled);target("strap_left",Vector3(-.29,.21,-1.21),.09,sled);target("strap_right",Vector3(.29,.21,-1.21),.09,sled)

	if step.is_valid():await step.call("Материалы и освещение")
	household_world=CabinHouseholdWorld.new();household_world.setup(self)
	material_upgrade.visit(self)
	light_setup()
	apply_visual_settings()
func near_height(x:float,z:float)->float:
	return -.68+minf(1,Vector2(x,z).length()/15)*(.45*sin(x*.15)*cos(z*.13)+.2*sin(z*.25))
func distant_height(x:float,z:float)->float:
	var blend:=clampf((maxf(absf(x),absf(z))-60)/65,0,1)
	var h:=8*sin(x*.021+1)*cos(z*.019)+14*exp(-((x-86)**2+(z-100)**2)/4300)+25*exp(-((x+120)**2+(z-135)**2)/3600)+14*exp(-((x-130)**2+(z+100)**2)/3000)
	return near_height(x,z)+blend*(h+9+2*sin(x*.08)*cos(z*.071))
func find_mesh(n:Node)->MeshInstance3D:
	if n is MeshInstance3D:return n
	for c in n.get_children():
		var found:=find_mesh(c)
		if found!=null:return found
	return null
func apply_land_snow(root:Node,mat:ShaderMaterial)->void:
	if root is MeshInstance3D:
		root.material_override=mat
		var m:=root as MeshInstance3D
		land_snow_sectors.append({"mesh":m,"box":m.global_transform*m.get_aabb(),"lod":0})
		# Very shallow polar sunlight caused regular self-shadow acne on the
		# valley grid. Land receives shadows from cabin, trees and vehicles;
		# it does not cast its own noisy shadow mesh (same policy as near ground).
		root.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in root.get_children():
		if not c is StaticBody3D:apply_land_snow(c,mat)
func update_land_snow(camera_pos:Vector3,force:bool=false)->void:
	if land_snow_materials.size()!=3:return
	var profile:=visual_profile.index
	if not force and profile==land_snow_profile and (profile!=0 or camera_pos.distance_squared_to(land_snow_center)<16.):return
	var switched_profile:=profile!=land_snow_profile
	land_snow_profile=profile;land_snow_center=camera_pos
	for sector in land_snow_sectors:
		var selected:=0
		if profile==0:
			var box:AABB=sector.box
			var offset:=Vector2(camera_pos.x-clampf(camera_pos.x,box.position.x,box.end.x),camera_pos.z-clampf(camera_pos.z,box.position.z,box.end.z))
			# Near normal depth is exactly zero at 60m. 70/80m AABB
			# hysteresis leaves a buffer for vehicle speed and prevents popping.
			var boundary:=70. if (not switched_profile and int(sector.lod)==2) else 80.
			selected=2 if offset.length_squared()>boundary*boundary else 1
		if int(sector.lod)!=selected:
			sector.mesh.material_override=land_snow_materials[selected];sector.lod=selected
func _process(dt:float)->void:
	if visual_profile.index!=0:return
	land_snow_elapsed+=dt
	if land_snow_elapsed<.25:return
	land_snow_elapsed=0.
	var camera:=get_viewport().get_camera_3d()
	if camera!=null:update_land_snow(camera.global_position)
func make_snow_collision(mesh:MeshInstance3D)->void:
	mesh.create_trimesh_collision()
	for child in mesh.get_children():
		if child is StaticBody3D:child.add_to_group(&"snow_footing")
func terrain_colliders(root:Node)->void:
	if root is MeshInstance3D:make_snow_collision(root)
	for c in root.get_children():if not c is StaticBody3D:terrain_colliders(c)
# Planting and LODs are deterministic for stable revisits / save compatibility.
func forest_density(x:float,z:float)->float:
	return clampf(.52+.28*sin(x*.073+z*.017)*cos(z*.057-x*.011)+.20*cos(x*.021-z*.033),.08,.96)
func forest()->void:
	var rng:=RandomNumberGenerator.new();rng.seed=792
	var locations:Array[Vector3]=[]
	# Spruces stay rooted at the original elevation; new snow can bury their stems.
	# Existing clearing in front of large cabin windows and parked vehicle.
	# Patchy acceptance builds thickets and glades instead of a uniform ring.
	for i in range(330):
		if locations.size()>=144:break
		var angle:=rng.randf_range(-PI,PI);var radius:=rng.randf_range(15,159)
		var x:=cos(angle)*radius;var z:=sin(angle)*radius
		if z>3 and absf(x)<8+z*.10:continue
		if Vector2(x-10,z-7).length()<8 or float(surface.nearest(Vector3(x,0,z)).distance)<8:continue
		if rng.randf()>forest_density(x,z)*1.28:continue
		locations.append(Vector3(x,surface.height_at(x,z,false),z))
	for loc in [Vector2(-12,10),Vector2(-9,20),Vector2(12,21),Vector2(15,14),Vector2(-13,-7),Vector2(8,-16)]:
		locations.append(Vector3(loc.x,surface.height_at(loc.x,loc.y,false),loc.y))
	# Keep the entire mission corridor physically clear, with thickets on the
	# embankments. No per-tree update scripts.
	for i in range(8,surface.route.size()-8,2):
		var p:=surface.route[i];var tangent:=(surface.route[i+1]-surface.route[i-1]).slide(Vector3.UP).normalized();var side:=Vector3.UP.cross(tangent)
		for sign_side in [-1,1]:
			var patch:=forest_density(p.x+side.x*float(sign_side)*22.,p.z+side.z*float(sign_side)*22.)
			for j in range(1 if patch<.30 else (3 if patch>.70 else 2)):
				var q:=p+side*float(sign_side)*rng.randf_range(12,37)+tangent*rng.randf_range(-7,7)
				if q.z>820 or float(surface.nearest(q).distance)<8:continue
				q.y=surface.height_at(q.x,q.z,false);locations.append(q)
	# Original Blender collection: one shared vertex-color mesh per morphology
	# and distance band (8 silhouettes * 3 LOD), single material and wind.
	forest_wind=ShaderMaterial.new()
	forest_wind.shader=load("res://graphics/forest_wind.gdshader")
	var atlas:Texture2D=load("res://graphics/textures/stage18_spruce_needles.png")
	forest_wind.set_shader_parameter("needle_atlas",atlas)
	forest_far=ShaderMaterial.new()
	forest_far.shader=load("res://graphics/forest_far.gdshader")
	forest_far.set_shader_parameter("needle_atlas",atlas)
	for lod in ["near","mid","far"]:
		var packed:=load("res://assets/spruce_stage18_"+str(lod)+".glb") as PackedScene
		var node:=packed.instantiate()
		for variant in range(FOREST_VARIANTS):
			var mi:=node.find_child("Spruce%02d"%variant,true,false) as MeshInstance3D
			assert(mi!=null,"Missing original forest mesh %s %d"%[lod,variant])
			# Keep the original imported ArrayMesh/RID, avoiding a GPU
			# mesh duplicate per species/LOD. Material overrides are
			# per-batch and never mutate cached Blender imports.
			forest_meshes.append(mi.mesh)
		node.free()
	# Species prefer their own spatial microhabitats. Tall mature forms remain
	# common, young growth and tree-line variants are less frequent.
	var species:=[0,0,1,2,2,3,4,5,6,7,0,1]
	for i in range(locations.size()):
		var p:=locations[i]
		var variant:int=species[rng.randi_range(0,species.size()-1)]
		var size:=rng.randf_range(.78,1.24);var width:=size*rng.randf_range(.84,1.13)
		var scale_v:=Vector3(width,size,width)
		var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(scale_v)
		var cell:=str(int(floor(p.x/36)))+":"+str(int(floor(p.z/36)))
		var far_cell:=str(int(floor(p.x/72)))+":"+str(int(floor(p.z/72)))
		var prefix:=str(variant)+":"
		forest_instances.append({"transform":Transform3D(basis,p),"variant":variant,
			"canopy":2.7*width,"lod":-1,"cast":false,"keys":["0:"+prefix+cell,"1:"+prefix+cell,"2:"+prefix+far_cell]})
		if p.length()<28 or float(surface.nearest(p).distance)<24:
			var trunk_height:=minf(5.6,float(FOREST_HEIGHTS[variant])*.85)*size
			collider(p+Vector3(0,trunk_height*.5,0),Vector3(.32*width,trunk_height,.32*width))
	update_forest(Vector3.ZERO,999.)

# Individual distance to the canopy, not the closest tree in a heterogeneous
# cell, determines a tree's LOD. The visible near-card geometry and atlas are
# unchanged. Far trees of the same original silhouette share wider cells.
# Repack only membership changes; no per-tree scripts or full rebuild per frame.
func update_forest(p:Vector3,dt:float)->void:
	forest_refresh+=dt
	if forest_refresh<.4:return
	forest_refresh=0.
	if forest_wind!=null and weather!=null:
		forest_wind.set_shader_parameter("wind_strength",weather.wind_strength)
		forest_wind.set_shader_parameter("wind_direction",weather.wind_direction)
	var force:=dt>100.
	if not force and forest_last_position.is_finite() and p.distance_squared_to(forest_last_position)<.25:return
	forest_last_position=p
	var near_limit:=float(visual_profile.values.forest);var mid_limit:=near_limit*2.35
	var shadow_limit:=float(visual_profile.values.shadow)+4.
	var changed:=force
	for tree in forest_instances:
		var t:Transform3D=tree.transform
		var dist:=maxf(0.,Vector2(p.x-t.origin.x,p.z-t.origin.z).length()-float(tree.canopy))
		var current:int=tree.lod
		var want:=0 if dist<near_limit else (1 if dist<mid_limit else 2)
		if not force:
			if current==0 and dist<near_limit+5.:want=0
			if current==1 and dist<mid_limit+7. and dist>=near_limit:want=1
		if want!=current:
			tree.lod=want;changed=true
		# Caster range is independent of geometry range. A mid-LOD tree
		# within the sun's configured shadow reach still casts a shadow.
		var cast_now:=want<2 and (want==0 or visual_profile.index>=2 or dist<shadow_limit)
		if cast_now!=bool(tree.cast):
			tree.cast=cast_now;changed=true
	if not changed:return
	var desired:Dictionary={}
	for i in range(forest_instances.size()):
		var tree:Dictionary=forest_instances[i]
		var key:String=tree.keys[int(tree.lod)]
		if not desired.has(key):desired[key]=[]
		desired[key].append(i)
	var obsolete:Array[String]=[]
	for key in forest_buckets:
		if not desired.has(key):obsolete.append(key)
	for key in obsolete:
		var stale:MultiMeshInstance3D=forest_buckets[key].node
		stale.visible=false;stale.queue_free()
		forest_buckets.erase(key)
	forest_groups.clear()
	for key in desired:
		var indices:Array=desired[key]
		var tree:Dictionary=forest_instances[int(indices[0])]
		var lod:int=tree.lod;var variant:int=tree.variant
		var bucket:Dictionary={}
		var inst:MultiMeshInstance3D
		if forest_buckets.has(key):
			bucket=forest_buckets[key];inst=bucket.node
		else:
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=forest_meshes[lod*FOREST_VARIANTS+variant]
			inst=MultiMeshInstance3D.new();inst.name="SpruceGroup_"+str(key).replace(":","_")
			inst.multimesh=mm;inst.material_override=forest_far if lod==2 else forest_wind
			add_child(inst)
			bucket={"node":inst,"indices":[],"lod":lod,"variant":variant}
			forest_buckets[key]=bucket
		if bucket.indices!=indices:
			var mm:MultiMesh=inst.multimesh;mm.instance_count=indices.size()
			for i in range(indices.size()):
				mm.set_instance_transform(i,forest_instances[int(indices[i])].transform)
			bucket.indices=indices
		var cast_group:=false
		for i in indices:
			if bool(forest_instances[int(i)].cast):
				cast_group=true;break
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_group else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bucket.lod=lod
		forest_groups.append(bucket)
# Original leafless dwarf willow and alder. The woody stems are only
# 0.3–1 m tall, flexible and traversable; they never block the vehicle route.
# Each separate spatial patch uses shared mesh/material RIDs, and is culled
# beyond the distance at which individual twigs occupy a screen pixel.
func build_winter_scrub()->void:
	var source:Node3D=(load("res://assets/stage30_winter_scrub.glb") as PackedScene).instantiate()
	var meshes:Array[Mesh]=[]
	for i in 3:
		var obj:=source.find_child("WinterScrub%d"%i,true,false) as MeshInstance3D
		assert(obj!=null)
		meshes.append(obj.mesh)
	source.free()
	var bark:=StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo=true
	bark.albedo_texture=load("res://graphics/textures/stage30_stone_grain.png")
	bark.roughness=.93
	bark.metallic_specular=.16
	bark.cull_mode=BaseMaterial3D.CULL_DISABLED
	var root:=Node3D.new()
	root.name="WinterUnderstory"
	add_child(root)
	var rng:=RandomNumberGenerator.new()
	rng.seed=30191
	var centers:Array[Vector3]=[]
	# Low vegetation in the gaps around existing conifer roots.
	for i in range(forest_instances.size()):
		var p:Vector3=forest_instances[i].transform.origin
		if p.length()<10. or p.length()>30. or float(surface.nearest(p).distance)<9.:continue
		if centers.size()>=8:break
		if centers.any(func(q:Vector3)->bool:return q.distance_to(p)<7.):continue
		centers.append(p+Vector3(rng.randf_range(-2.,2.),0,rng.randf_range(-2.,2.)))
	# Patchy banks, never the clear driving path or ice rescue staging area.
	var distance:=34.
	while distance<surface.length-115.:
		var p:=surface.position_at(distance)
		var heading:=(surface.position_at(distance+3.)-surface.position_at(distance-3.)).slide(Vector3.UP).normalized()
		var side:=Vector3.UP.cross(heading)
		var sign_side:float=-1. if centers.size()%3==0 else 1.
		var q:=p+side*sign_side*rng.randf_range(8.5,13.8)
		if q.z<810. and q.z>5.:centers.append(q)
		distance+=rng.randf_range(31.,51.)
	var placed:Array[Vector3]=[]
	for ci in centers.size():
		var c:=centers[ci]
		var transforms:Array[Transform3D]=[]
		for j in 5:
			var p:=c+Vector3(rng.randf_range(-3.4,3.4),0,rng.randf_range(-3.4,3.4))
			if float(surface.nearest(p).distance)<7.2 or Vector2(p.x,p.z).length()<8.5 or p.z>810.:continue
			p.y=surface.height_at(p.x,p.z)-.060
			if placed.any(func(q:Vector3)->bool:return q.distance_to(p)<1.15):continue
			placed.append(p)
			var height:=rng.randf_range(.57,1.10)
			var width:=height*rng.randf_range(.85,1.30)
			transforms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(width,height,width)),p))
		if transforms.is_empty():continue
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=meshes[ci%3]
		m.instance_count=transforms.size()
		for i in transforms.size():m.set_instance_transform(i,transforms[i])
		var patch:=MultiMeshInstance3D.new()
		patch.name="ScrubPatch_%02d"%ci
		patch.multimesh=m
		patch.material_override=bark
		patch.visibility_range_end=100.
		patch.visibility_range_end_margin=7.
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(patch)
		# CPU fixture works in Godot Dummy, which doesn't retain GPU matrices.
		patch.set_meta("planted",transforms)
func build_markers()->void:
	var s:=31.
	while s<surface.length-15:
		var p:=surface.position_at(s);var dir:=(surface.position_at(s+2)-surface.position_at(s-2)).slide(Vector3.UP).normalized();var side:=Vector3.UP.cross(dir);var q:=p+side*3.3;q.y=surface.height_at(q.x,q.z);asset("blue_marker",q)
		s+=43.
	# Temporary sign at the actual lake approach, the next art stage adds a bespoke physical sign.
	var p:=surface.position_at(surface.length-54);var dir:=(surface.position_at(surface.length-50)-p).slide(Vector3.UP).normalized();var q:=p+Vector3.UP.cross(dir)*4;q.y=surface.height_at(q.x,q.z);asset("blue_marker",q)
	var label:=Label3D.new();label.text="LAKE / ВЕХА 3";label.font_size=42;label.pixel_size=.007;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.position=q+Vector3(0,1.44,0);add_child(label)
func gear_item(id:String,model:String,p:Vector3,offset:Vector3,radius:float)->void:
	item(id,model,p,offset,radius);gear_initial[id]=p
func build_gear_display()->void:
	asset("stage23_entry_drying",Vector3(4.06,0,1.66))
	asset("gear_rack",Vector3(3.83,.02,-.67));target("gear_bench",Vector3(3.13,.48,.68),.075)
	gear_item("trousers","gear_trousers_stage15" if not "--legacy-character" in OS.get_cmdline_user_args() else "gear_trousers",Vector3(3.16,.49,.25),Vector3(0,.09,0),.14)
	gear_item("boot_l","gear_boot_stage15_0" if not "--legacy-character" in OS.get_cmdline_user_args() else "gear_boot_0",Vector3(2.94,.035,.43),Vector3(0,.12,-.025),.10)
	gear_item("boot_r","gear_boot_stage15_1" if not "--legacy-character" in OS.get_cmdline_user_args() else "gear_boot_1",Vector3(3.38,.035,.43),Vector3(0,.12,-.025),.10)
	gear_item("parka","gear_parka_stage15" if not "--legacy-character" in OS.get_cmdline_user_args() else "gear_parka",Vector3(3.71,.69,1.65),Vector3(0,.49,.15),.19)
	gear_item("helmet","gear_helmet",Vector3(3.78,.895,-.63),Vector3(0,.13,-.11),.13)
	asset("gear_headlamp",Vector3(0,.13,-.13),objects.helmet)
	gear_item("glove_l",right_hand_asset() if stage09_hand_preview else "gear_glove_0",Vector3(3.65,1.245,-.92),Vector3(0,.045,-.02),.07)
	gear_item("glove_r",right_hand_asset(),Vector3(3.66,1.245,-.65),Vector3(0,.045,-.02),.07)
	if right_hand_preview():show_stage06_sleeve(objects.glove_r,false)
	if stage09_hand_preview:objects.glove_l.scale.x=-1.;show_stage06_sleeve(objects.glove_l,false)
	gear_item("portable_radio","gear_radio",Vector3(3.79,1.245,-.38),Vector3(0,.10,0),.07)
	gear_item("bag","gear_bag",Vector3(3.66,.08,-.64),Vector3(0,.18,0),.20)
	gear_item("throw_kit","gear_throw",Vector3(3.73,.52,-.93),Vector3(0,.13,0),.085)
	gear_item("thermal","gear_blanket",Vector3(3.71,.52,-.62),Vector3(0,.07,0),.10)
	gear_item("beacon","gear_beacon",Vector3(3.71,.52,-.36),Vector3(0,.09,0),.08)
# The GLB has a single amber surface for the two ceiling strips AND the exterior
# sconce. Keep the original geometry/PBR values, but let each circuit switch
# only its own emission. The shell mesh is fixed in world coordinates.
func bind_shell_fixtures(shell:Node3D)->void:
	var mesh:=find_mesh(shell)
	if mesh==null:return
	for i in range(mesh.mesh.get_surface_count()):
		var source:=mesh.get_active_material(i) as StandardMaterial3D
		if source==null or source.resource_name!="Warm amber" or not source.emission_enabled:continue
		var shader:=Shader.new()
		shader.code="""shader_type spatial;
uniform vec4 base : source_color;
uniform vec4 glow : source_color;
uniform float gain;
uniform float rough;
uniform float metal;
uniform float spec;
uniform float ceiling_on = 1.0;
uniform float porch_on = 0.0;
varying float is_porch;
void vertex(){ is_porch = step(4.0, (MODEL_MATRIX * vec4(VERTEX, 1.0)).x); }
void fragment(){
	ALBEDO=base.rgb; ROUGHNESS=rough; METALLIC=metal; SPECULAR=spec;
	EMISSION=glow.rgb * gain * mix(ceiling_on,porch_on,is_porch);
}"""
		shell_lens=ShaderMaterial.new();shell_lens.shader=shader
		shell_lens.set_shader_parameter("base",source.albedo_color)
		shell_lens.set_shader_parameter("glow",source.emission)
		shell_lens.set_shader_parameter("gain",source.emission_energy_multiplier)
		shell_lens.set_shader_parameter("rough",source.roughness)
		shell_lens.set_shader_parameter("metal",source.metallic)
		shell_lens.set_shader_parameter("spec",source.metallic_specular)
		mesh.set_surface_override_material(i,shell_lens)
		return

func bind_diffusers(fixture:Node,emitters:Dictionary)->void:
	if fixture is MeshInstance3D and fixture.mesh!=null:
		for i in range(fixture.mesh.get_surface_count()):
			var mat:StandardMaterial3D=fixture.get_active_material(i) as StandardMaterial3D
			if mat==null or not mat.emission_enabled:continue
			var local:=mat.duplicate() as StandardMaterial3D
			fixture.set_surface_override_material(i,local);emitters[local]=local.emission_energy_multiplier
	for child in fixture.get_children():bind_diffusers(child,emitters)

func power_diffusers(emitters:Dictionary,on:bool)->void:
	for mat:StandardMaterial3D in emitters:
		var gain:float=float(emitters[mat]) if on else 0.
		if mat.emission_energy_multiplier!=gain:mat.emission_energy_multiplier=gain

func sync_porch_lens()->void:
	if shell_lens!=null:shell_lens.set_shader_parameter("porch_on",1. if porch.visible else 0.)

func light_setup()->void:
	var env_node:=WorldEnvironment.new();env_node.name="WinterEnvironment";add_child(env_node);sky_env=Environment.new();env_node.environment=sky_env
	var sky:=Sky.new();sky_shader=ShaderMaterial.new();sky_shader.shader=load("res://graphics/winter_sky.gdshader");sky_shader.set_shader_parameter("cloud_map",load("res://graphics/textures/stage04_cloud_density.png"));
	if RenderingServer.get_current_rendering_method()=="forward_plus":sky.sky_material=sky_shader
	else:
		var first_sky:=PanoramaSkyMaterial.new();first_sky.panorama=load("res://graphics/textures/sky05/phase0_cloud2.jpg");sky.sky_material=first_sky
	sky.radiance_size=Sky.RADIANCE_SIZE_32;sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	sky_env.sky=sky;sky_env.background_mode=Environment.BG_SKY
	sky_env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;sky_env.ambient_light_color=Color(.65,.70,.73);sky_env.ambient_light_energy=.46;sky_env.ambient_light_sky_contribution=.72
	sky_env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	sky_env.tonemap_mode=Environment.TONE_MAPPER_REINHARDT
	sky_env.fog_enabled=true;sky_env.fog_light_color=Color(.70,.75,.78);sky_env.fog_light_energy=.62;sky_env.fog_sun_scatter=.16;sky_env.fog_sky_affect=.50
	sun=DirectionalLight3D.new();sun.name="LowWinterSun";sun.rotation_degrees=Vector3(-7,-38,0);sun.light_color=Color(.99,.95,.87);sun.light_energy=.62;sun.shadow_enabled=true;sun.shadow_bias=.12;sun.shadow_normal_bias=.95;sun.shadow_opacity=.80;sun.directional_shadow_blend_splits=true;sun.directional_shadow_fade_start=.76;sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS;add_child(sun)
	# Two modelled hanging fixtures, actual downward light rather than invisible ceiling floodlights.
	for x in [-2.1,2.2]:
		var p:=Vector3(x,2.72,.12)
		bind_diffusers(asset("warm_pendant",p),pendant_emitters)
		var l:=SpotLight3D.new();l.name="PendantDownlight";l.position=p+Vector3(0,-.045,0);l.rotation_degrees.x=-90.;l.light_color=Color(1.,.83,.65);l.light_energy=1.55;l.spot_range=5.1;l.spot_angle=68.;l.spot_attenuation=1.1;l.shadow_enabled=true;l.shadow_bias=.035;l.shadow_normal_bias=.55;add_child(l);key_lights.append(l)
		# Diffuse bounce approximation, close range and low energy only.
		var bounce:=OmniLight3D.new();bounce.name="PendantBounce";bounce.position=Vector3(x,1.10,.28);bounce.light_color=Color(1.,.78,.59);bounce.light_energy=.23;bounce.omni_range=2.85;bounce.shadow_enabled=false;add_child(bounce);pendant_bounces.append(bounce);warm_lights.append(bounce)
	var desk:=OmniLight3D.new();desk.name="DeskLamp";desk.position=Vector3(-3.04,1.215,1.54);desk.light_color=Color(1.,.72,.44);desk.light_energy=.60;desk.omni_range=1.7;desk.shadow_enabled=false;add_child(desk);warm_lights.append(desk)
	bind_diffusers(asset("bedside_lamp",Vector3(-2.06,.705,-2.14)),bedside_emitters)
	var bedlight:=OmniLight3D.new();bedlight.name="BedsideWarmLight";bedlight.position=Vector3(-2.06,.98,-2.14);bedlight.light_color=Color(1.,.67,.37);bedlight.light_energy=.88;bedlight.omni_range=2.5;bedlight.shadow_enabled=false;bedlight.shadow_bias=.06;add_child(bedlight);warm_lights.append(bedlight);bedside_light=bedlight
	var counterlight:=SpotLight3D.new();counterlight.name="KitchenWarmTaskLight";counterlight.position=Vector3(1.76,2.1,-1.7);counterlight.rotation_degrees.x=-90;counterlight.light_color=Color(1.,.76,.49);counterlight.light_energy=.76;counterlight.spot_range=1.75;counterlight.spot_angle=60.;counterlight.shadow_enabled=false;add_child(counterlight)
	# Reuse the switched wall light. Its broad beam falls on the steps and
	# parked sled, not on the far side of the solid cabin wall.
	porch=SpotLight3D.new();porch.name="PorchSconce";porch.position=Vector3(4.43,2.27,.61)
	porch.light_color=Color(1.,.77,.50);porch.light_energy=2.0;porch.spot_range=12.
	porch.spot_angle=57.;porch.spot_angle_attenuation=.9;porch.spot_attenuation=1.3
	porch.shadow_enabled=false;add_child(porch)
	porch.look_at(to_global(Vector3(8.7,-.4,4.2)),Vector3.UP)
	porch.visibility_changed.connect(sync_porch_lens);porch.visible=false
	weather=ArcticWeather.new();weather.name="NorthernWinter";add_child(weather);weather.setup(self)
func set_interior_light(on:bool)->void:
	for l in key_lights:l.visible=on
	for l in pendant_bounces:l.visible=on
	power_diffusers(pendant_emitters,on)
	if shell_lens!=null:shell_lens.set_shader_parameter("ceiling_on",1. if on else 0.)
	var rocker:=switch_visual.find_child("Rocker",true,false) as Node3D
	if rocker!=null:rocker.rotation.x=.06 if on else -.06
func set_zone_light(zones:Dictionary)->void:
	if bedside_light!=null:
		bedside_light.visible=bool(zones.get("bedside",true))
		power_diffusers(bedside_emitters,bedside_light.visible)
	var desk:=get_node_or_null("DeskLamp") as Light3D
	if desk!=null:desk.visible=bool(zones.get("desk",true))
	var task:=get_node_or_null("KitchenWarmTaskLight") as Light3D
	if task!=null:task.visible=bool(zones.get("kitchen",false))
	if zone_switches.has("kitchen"):
		var rocker:=zone_switches.kitchen.find_child("Rocker",true,false) as Node3D
		if rocker!=null:rocker.rotation.x=.06 if zones.get("kitchen",false) else -.06
func set_tap(on:bool)->void:
	if is_instance_valid(sink_stream):sink_stream.visible=on
func set_mug_water(water:bool)->void:
	var m:=find_mesh(cup_liquid)
	var wanted:Material=clear_water_material if water else coffee_original_material
	if m!=null and m.material_override!=wanted:m.material_override=wanted
func set_dash_snow(on:bool)->void:
	if is_instance_valid(dash_snow_visual):dash_snow_visual.visible=on
	set_target_enabled("dash_snow",on)
func apply_visual_settings()->void:
	if sun==null:return
	var v:=visual_profile.values
	sky_shader.set_shader_parameter("cloud_cover",float(v.cloud));sky_env.tonemap_exposure=float(v.exposure);sky_env.fog_density=float(v.fog);sky_env.fog_enabled=float(v.fog)>0.
	var sky_size:=Sky.RADIANCE_SIZE_32 if visual_profile.index==0 else Sky.RADIANCE_SIZE_64 if visual_profile.index<3 else Sky.RADIANCE_SIZE_128
	if sky_env.sky.radiance_size!=sky_size:sky_env.sky.radiance_size=sky_size
	var atlas:=2048 if visual_profile.index<2 else 4096;var use16:=visual_profile.index<3
	if atlas!=shadow_atlas_size or use16!=shadow_atlas_16:
		RenderingServer.directional_shadow_atlas_set_size(atlas,use16);shadow_atlas_size=atlas;shadow_atlas_16=use16
	# Economy/Compatibility: a single orthographic shadow projection retains
	# the configured reach/atlas and every caster. Paired graphical profiling
	# showed redundant cascade submissions near the cabin were costly.
	# Higher profiles and Forward+ keep the original parallel split policy.
	sun.directional_shadow_max_distance=float(v.shadow)
	if visual_profile.index==0:
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if RenderingServer.get_current_rendering_method()=="gl_compatibility" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	else:
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	for i in range(key_lights.size()):key_lights[i].shadow_enabled=i==0 or bool(v.local)
	if bedside_light!=null:bedside_light.shadow_enabled=bool(v.local) and visual_profile.index>=1
	var snow_camera:=get_viewport().get_camera_3d()
	update_land_snow(snow_camera.global_position if snow_camera!=null else Vector3.ZERO,true)
	detail_high=visual_profile.index>=2
	var forward:=RenderingServer.get_current_rendering_method()=="forward_plus"
	if forward and visual_profile.index>=2 and not is_instance_valid(room_reflection):
		room_reflection=ReflectionProbe.new();room_reflection.name="CabinInteriorReflection";room_reflection.size=Vector3(8.15,3.8,4.6);room_reflection.position=Vector3(0,1.9,0);room_reflection.interior=true;room_reflection.box_projection=true;room_reflection.update_mode=ReflectionProbe.UPDATE_ONCE;add_child(room_reflection)
	if is_instance_valid(room_reflection):room_reflection.visible=forward and visual_profile.index>=2
	sky_env.ssao_enabled=forward and visual_profile.index>=2;sky_env.ssil_enabled=forward and visual_profile.index>=3;sky_env.ssr_enabled=forward and visual_profile.index>=2
	get_viewport().msaa_3d=int(v.msaa)
	get_viewport().scaling_3d_scale=float(v.get("render_scale",1.))
	if sled!=null:sled.ride_camera.far=float(v.far);sled.lamp.shadow_enabled=visual_profile.index>=1
	if weather!=null:weather.set_quality(visual_profile.index);weather.refresh_sky()
	for group in forest_groups:group.lod=-1
	forest_refresh=999.;var camera:=get_viewport().get_camera_3d();update_forest(camera.global_position if camera!=null else Vector3.ZERO,999.)
