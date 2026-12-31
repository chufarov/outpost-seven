extends SceneTree
# Exercise real terrain materials in Main, moving the cached LOD origin and
# switching actual profile settings. No simulated claim about GPU timings.
var checked:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checked+=1
	if not ok:failed+=1;push_error("FAIL "+label)
func counts(c:CabinWorld)->Array[int]:
	var result:Array[int]=[0,0,0]
	for s in c.land_snow_sectors:result[int(s.lod)]+=1
	return result
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var c:CabinWorld=g.cabin
	c.visual_profile.choose(0);c.apply_visual_settings()
	c.update_land_snow(Vector3.ZERO,true)
	var home:=counts(c)
	check(home[0]==0 and home[1]>0 and home[2]>0 and home[1]+home[2]==113,"economy has shared near/far variants")
	var mat:=c.land_snow_materials[0]
	for s in c.land_snow_sectors:
		var m:=s.mesh.material_override as ShaderMaterial
		var ok:=m==c.land_snow_materials[int(s.lod)]
		for tag in ["route_distance","route_origin","route_size","snow_color","macro_map","rock_map"]:
			ok=ok and m.get_shader_parameter(tag)==mat.get_shader_parameter(tag)
		check(ok,"identical material-coordinate inputs for each sector")
	var old_center:=c.land_snow_center;c.update_land_snow(Vector3(1.,0.,0.))
	check(c.land_snow_center==old_center,"cache avoids scan for slight camera movement")
	c.update_land_snow(Vector3(0.,0.,520.),true)
	var far:=counts(c)
	check(far[1]>0 and far[2]>0 and c.land_snow_center.z==520.,"travel selects local sectors")
	for profile in [1,2,3]:
		c.visual_profile.choose(profile);c.apply_visual_settings();check(counts(c)==[113,0,0],"full original material at profile "+str(profile))
	c.visual_profile.choose(0);c.apply_visual_settings();check(counts(c)[0]==0,"live switch back to economy")
	check(c.land_snow_materials[2].shader.resource_path.ends_with("world_snow_far.gdshader"),"far uses separate shader permutation")
	print("STAGE19_SNOW_LOD ",checked-failed,"/",checked," home=",home," route=",far)
	await g.shutdown(failed)
