extends SceneTree
# Confirm Economy keeps directional + local shadows and all light circuits;
# higher profiles retain their original four-split high-detail policy.
var count:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	count+=1
	if not ok:
		failures+=1;push_error("STAGE28_CABIN_SHADOW_FAIL "+label)
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await physics_frame
	var c:CabinWorld=g.cabin
	var ranges:=[32.,52.,83.,125.]
	for i in 4:
		c.visual_profile.choose(i);c.apply_visual_settings()
		ck(c.sun.shadow_enabled,"directional shadows preserved")
		ck(is_equal_approx(c.sun.directional_shadow_max_distance,ranges[i]),"same distance")
		var actual:=c.sun.directional_shadow_mode
		var expected:=DirectionalLight3D.SHADOW_ORTHOGONAL if RenderingServer.get_current_rendering_method()=="gl_compatibility" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if i!=0:expected=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		ck(actual==expected,"quality "+str(i)+" shadow count")
		ck(c.key_lights.size()==2 and c.pendant_bounces.size()==2,"original pendants and bounces")
		ck(c.key_lights[0].shadow_enabled and c.key_lights[1].shadow_enabled==(i>0),"original pendant shadow policy")
		ck(c.bedside_light.shadow_enabled==(i>0),"original bedside shadow policy")
		c.set_interior_light(false)
		ck(not c.key_lights[0].visible and not c.key_lights[1].visible and not c.pendant_bounces[0].visible and not c.pendant_bounces[1].visible,"ceiling circuit off")
		c.set_interior_light(true)
		ck(c.key_lights[0].visible and c.key_lights[1].visible and c.pendant_bounces[0].visible and c.pendant_bounces[1].visible,"ceiling circuit on")
	ck(c.porch!=null and c.bedside_light!=null and c.get_node_or_null("DeskLamp")!=null and c.get_node_or_null("KitchenWarmTaskLight")!=null,"all remaining switchable lights")
	print("STAGE28_CABIN_SHADOW ",count-failures,"/",count)
	await g.shutdown(0 if failures==0 else 1)
