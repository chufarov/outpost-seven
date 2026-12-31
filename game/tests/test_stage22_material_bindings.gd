extends SceneTree
# Test actual imported material overrides and state on both in-hand and hung gear.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1;push_error("FAIL "+label)
func mat_at(node:Node,pattern:String)->ShaderMaterial:
	if not is_instance_valid(node):return null
	var m:=node.find_child(pattern,true,false) as MeshInstance3D
	return m.get_active_material(0) as ShaderMaterial if m!=null else null
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.set_process(false);g.set_physics_process(false)
	var gear:OutpostEquipment=g.departure.gear
	for item in OutpostEquipment.WEATHER_RATES:gear.slots[item]="worn"
	gear.slots.boot_l="rack";gear.slots.glove_r="rack"
	gear.tick_clothing(65.,true,.8,true)
	g.body.weather_tick(.26,gear.snow_cover,gear.wetness,gear)
	for item in OutpostEquipment.WEATHER_RATES:
		var state:=gear.weather_for(item)
		check(g.body.garment_materials.has(item),"actual material group "+item)
		var all_match:=true
		for mat:ShaderMaterial in g.body.garment_materials.get(item,[]):
			all_match=all_match and is_equal_approx(float(mat.get_shader_parameter("snow_cover")),float(state.snow)) and is_equal_approx(float(mat.get_shader_parameter("wetness")),float(state.wet)) and is_equal_approx(float(mat.get_shader_parameter("ice_cover")),float(state.ice))
		check(all_match,"distinct values on "+item)
	var lm:=mat_at(g.departure.left_gear_glove,"Stage09_Glove_Continuous")
	var rm:=mat_at(g.departure.gear_glove,"Stage09_Glove_Continuous")
	check(lm!=null and rm!=null and lm!=rm,"independent left/right actual view gloves")
	check(lm!=null and rm!=null and float(lm.get_shader_parameter("snow_cover"))>float(rm.get_shader_parameter("snow_cover")),"view glove reflects its own exposure")
	var hung:=mat_at(g.cabin.objects.parka,"*WinterTorso")
	check(hung!=null and float(hung.get_shader_parameter("ice_cover"))>0.,"actual hanging parka material driven by state")
	var dry_before:=gear.weather_for("parka")
	gear.slots.parka="rack";gear.tick_clothing(90.,true,.9,false);g.body.weather_tick(.26,gear.snow_cover,gear.wetness,gear)
	check(hung!=null and float(hung.get_shader_parameter("snow_cover"))<float(dry_before.snow),"rack dries even while user goes out")
	check(hung!=null and float(hung.get_shader_parameter("ice_cover"))<float(dry_before.ice),"visible thaw")
	check(g.body.skeleton.get_bone_count()==78,"preserved character rig")
	print("STAGE22_BINDINGS ",tests-failures,"/",tests)
	await g.shutdown(0 if failures==0 else 1)
