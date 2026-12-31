extends SceneTree
# Inspect actual lights and imported model materials inside the playable world.
# This checks switching and light geometry; it is not an image-quality test.
var tests:=0
var failures:=0

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:
		failures+=1
		push_error("FAIL "+label)
	else:
		print("PASS ",label)

func shade_power(emitters:Dictionary,on:bool)->bool:
	if emitters.is_empty():return false
	for mat:StandardMaterial3D in emitters:
		var target:=float(emitters[mat]) if on else 0.
		if not is_equal_approx(mat.emission_energy_multiplier,target):return false
	return true

func run()->void:
	var main=load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var c:CabinWorld=main.cabin
	check(c.pendant_emitters.size()==2 and c.bedside_emitters.size()==1,"three actual luminous shades")
	check(c.shell_lens!=null,"merged shell lens has two independent circuits")
	for on:bool in [false,true,false]:
		c.set_interior_light(on)
		check(c.key_lights.size()==2 and c.key_lights.all(func(l):return l.visible==on),"both spotlights "+str(on))
		check(c.pendant_bounces.size()==2 and c.pendant_bounces.all(func(l):return l.visible==on),"both bounce lights "+str(on))
		check(shade_power(c.pendant_emitters,on),"pendant shades "+str(on))
		c.set_zone_light({"bedside":not on})
		check(c.bedside_light.visible!=on and shade_power(c.bedside_emitters,not on),"bedside separately switched")
		c.porch.visible=not on
		check(c.shell_lens!=null and c.shell_lens.get_shader_parameter("ceiling_on")==float(on) and c.shell_lens.get_shader_parameter("porch_on")==float(not on),"strip and wall lens reflect switches")
	var to_sled:=c.sled.global_position-c.porch.global_position
	check(c.porch.spot_range>to_sled.length(),"parked sled within porch light range")
	check(rad_to_deg((-c.porch.global_basis.z).angle_to(to_sled))<c.porch.spot_angle,"parked sled inside beam cone")
	var last_distance:=0.
	for i in range(4):
		c.visual_profile.choose(i);c.apply_visual_settings()
		check(c.sun.directional_shadow_max_distance>last_distance and c.sun.directional_shadow_blend_splits and c.sun.directional_shadow_fade_start<.8,"profile %d preserves range and fades shadow"%i)
		last_distance=c.sun.directional_shadow_max_distance
	print("STAGE21_LIGHTING ",tests-failures,"/",tests)
	await main.shutdown(0 if failures==0 else 1)
