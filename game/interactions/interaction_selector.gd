extends RefCounted
## Broad gaze search over the existing non-solid interaction areas. A physical
## visibility ray must agree before a candidate becomes actionable.
const PROFILE_VALUES={
	"wide":[4.0,30.0,1.8,.60,.40,.8],
	"standard":[3.6,18.0,1.35,.8,.35,.4],
	"precise":[3.5,12.0,1.1,1.0,.25,.1]
}
const SMALL=["alarm","holder","paper","spoon","jar","mug","mic","mic_hook","house_switch","postcard","brewer","lid","strap_left","strap_right","rescue_beacon"]
const LARGE=["entry","cabinet","blanket","sit","gear_bench","cargo_rack","mount","mount_right","dash_snow"]
const IMPORTANT=["rescue_bank","rescue_victim","rescue_team"]
const EXIT_ANGLE:=7.0
const EXIT_RANGE:=.35
const MAX_CANDIDATES:=10
const REFRESH_MS:=80
var profile_name:="wide"
var detection_distance:=4.0
var cone_degrees:=30.0
var interaction_radius_scale:=1.8
var selection_sensitivity:=.60
var stabilization_seconds:=.40
var hint_hold_seconds:=.40
var aim_assist:=.8
var auto_select_nearest:=true
var cycle_candidates:=true
var current_id:=""
var candidates:Array[Dictionary]=[]
var last_scan:=-99999
var last_scan_physics:=-99999
var last_selected_time:=-99999
var last_origin:=Vector3.INF
var last_forward:=Vector3.ZERO
var manual_id:=""
var ray_queries:=0
var total_ray_queries:=0

func set_profile(name:String)->void:
	var aliases={"free":"wide","comfort":"standard","realistic":"precise"}
	profile_name=str(aliases.get(name,name))
	if not PROFILE_VALUES.has(profile_name):profile_name="wide"
	var v:Array=PROFILE_VALUES[profile_name]
	detection_distance=v[0];cone_degrees=v[1];interaction_radius_scale=v[2];selection_sensitivity=v[3];stabilization_seconds=v[4];hint_hold_seconds=v[4];aim_assist=v[5]
	clear()

func configure(profile:Resource)->void:
	if profile==null:return
	for key in ["detection_distance","cone_degrees","interaction_radius_scale","selection_sensitivity","stabilization_seconds","hint_hold_seconds","aim_assist","auto_select_nearest","cycle_candidates"]:
		var value:Variant=profile.get(key)
		if value!=null:set(key,value)
	detection_distance=clampf(detection_distance,1.5,5.0);cone_degrees=clampf(cone_degrees,5.0,35.0);interaction_radius_scale=clampf(interaction_radius_scale,1.0,3.0)
	clear()

func clear()->void:
	current_id="";manual_id="";candidates.clear();last_scan=-99999;last_scan_physics=-99999;last_selected_time=-99999;last_origin=Vector3.INF;last_forward=Vector3.ZERO

func detect_for(id:String)->float:
	var limit:=2.8
	if id in SMALL:limit=2.5
	elif id=="entry":limit=3.5
	elif id in ["mount","mount_right","dash_snow","cargo_rack"]:limit=4.5
	elif id in IMPORTANT:limit=5.0
	elif id in LARGE:limit=3.0
	return limit * clampf(detection_distance/4.0,.4,1.25)

func reach_for(id:String)->float:
	# Interaction start reach differs from visibility; never increases without
	# bound with a detection profile. Larger surfaces may be operated further away.
	if id in IMPORTANT:return 2.4
	if id in ["entry","cabinet","mount","mount_right","cargo_rack","dash_snow","sit","blanket"]:return 2.25
	return 1.75 if cone_degrees<15.0 else 2.05

func _active(area:Area3D)->bool:
	return is_instance_valid(area) and area.is_inside_tree() and (area.collision_layer & 2)!=0

func _geometry(area:Area3D,observer:Vector3)->Dictionary:
	# Single-shape objects are unchanged. A two-sided moving handle keeps one
	# action ID but uses the nearest actual sphere, not a larger through-door zone.
	var chosen:CollisionShape3D
	var closest:=INF
	for n in area.get_children():
		if n is CollisionShape3D and n.shape is SphereShape3D and not n.disabled:
			var d:=observer.distance_squared_to(n.global_position)
			if d<closest:closest=d;chosen=n
	if chosen!=null:
		var scale:=chosen.global_basis.get_scale().abs()
		return {"center":chosen.global_position,"radius":(chosen.shape as SphereShape3D).radius*maxf(scale.x,maxf(scale.y,scale.z))}
	return {"center":area.global_position,"radius":.10}

func _ray(camera:Camera3D,from:Vector3,to:Vector3,mask:int,areas:bool)->Dictionary:
	ray_queries+=1;total_ray_queries+=1
	var q:=PhysicsRayQueryParameters3D.create(from,to,mask)
	q.collide_with_areas=areas;q.collide_with_bodies=true;q.hit_from_inside=true
	return camera.get_world_3d().direct_space_state.intersect_ray(q)

func _visible(camera:Camera3D,origin:Vector3,point:Vector3)->bool:
	if origin.distance_squared_to(point)<.00001:return true
	return _ray(camera,origin,point,1,false).is_empty()

func _candidate(camera:Camera3D,id:String,area:Area3D,old:String,context:Dictionary)->Dictionary:
	if not _active(area):return {}
	var origin:=camera.global_position
	var g:=_geometry(area,origin)
	var forward:=-camera.global_basis.z.normalized()
	var center:Vector3=g.center
	var radius:float=g.radius
	var vector:=center-origin
	var dist:=vector.length()
	if dist<.001:return {}
	var limit:=detect_for(id)
	var exit_extra:=EXIT_RANGE if id==old else 0.0
	var surface_distance:=maxf(0.,dist-radius)
	if surface_distance>limit+exit_extra:return {}
	var angle:=rad_to_deg(acos(clampf(forward.dot(vector/dist),-1.,1.)))
	var angular_radius:=rad_to_deg(asin(clampf(radius/dist,0.,1.)))
	var assist_radius:=clampf(angular_radius*interaction_radius_scale,0.,12.)
	var effective_angle:=maxf(0.,angle-assist_radius)
	var allowed:=cone_degrees+(EXIT_ANGLE if id==old else 0.)
	if effective_angle>allowed:return {}
	var score:=.35*(1.-clampf(effective_angle/allowed,0.,1.))+.20*(1.-clampf(surface_distance/limit,0.,1.))+.15*clampf(float(context.get(id,0.)),0.,1.)
	# Small targets receive mild priority; huge nearby surface won't overwhelm
	# a small cup or switch at approximately the same screen location.
	if id in SMALL:score+=.045*aim_assist
	if id==old:score+=.10
	return {"id":id,"center":center,"radius":radius,"distance":surface_distance,"angle":effective_angle,"score":score}

func _visible_candidate(camera:Camera3D,c:Dictionary)->bool:
	var origin:=camera.global_position
	var center:Vector3=c.center
	var radius:float=c.radius
	var dir:=(center-origin).normalized()
	# Only actual sphere surface points, not inflated selection radius. Centre
	# direction and near edge are sampled; no line can see through a wall.
	var nearest:=center-dir*radius*.96
	if _visible(camera,origin,nearest):
		c.visible_point=nearest;return true
	var tangent:=(-camera.global_basis.z-dir*dir.dot(-camera.global_basis.z)).normalized()
	if tangent.length_squared()<.01:tangent=camera.global_basis.x
	var side:=center-dir*radius*.45+tangent*radius*.84
	if _visible(camera,origin,side):
		c.visible_point=side;return true
	return false

func _sort(a:Dictionary,b:Dictionary)->bool:
	if is_equal_approx(float(a.score),float(b.score)):return str(a.id)<str(b.id)
	return a.score>b.score

func _scan(camera:Camera3D,targets:Dictionary,context:Dictionary,allow_auto:bool=true)->void:
	ray_queries=0
	var old:=current_id
	var now:=Time.get_ticks_msec()
	var origin:=camera.global_position
	var forward:=-camera.global_basis.z.normalized()
	last_scan=now;last_scan_physics=Engine.get_physics_frames();last_origin=origin;last_forward=forward
	var direct:=""
	var hit:=_ray(camera,origin,origin+forward*maxf(5.,detection_distance*1.25),3,true)
	if not hit.is_empty():
		var hit_area:=hit.collider as Area3D
		if _active(hit_area):
			var id:=str(hit_area.get_meta("target_id",""))
			if targets.has(id) and hit_area==targets[id] and origin.distance_to(hit.position)<=detect_for(id):direct=id
	var broad:Array[Dictionary]=[]
	for raw_id in targets:
		var id:=str(raw_id)
		var area:=targets[raw_id] as Area3D
		var candidate:=_candidate(camera,id,area,old,context)
		if candidate.is_empty():continue
		if id==direct:candidate.score+=.20
		broad.append(candidate)
	broad.sort_custom(_sort);candidates.clear()
	# Direct ray already verifies unobstructed visibility. Always preserve it;
	# manual cycling may override only to another independently visible target.
	if direct!="":
		for c in broad:
			if c.id==direct:
				c.visible_point=hit.position;candidates.append(c);break
	for c in broad:
		if candidates.size()>=MAX_CANDIDATES or ray_queries>=1+MAX_CANDIDATES*2:break
		if c.id==direct:continue
		if _visible_candidate(camera,c):candidates.append(c)
	var best:=""
	if allow_auto:
		best=direct
		if best=="" and auto_select_nearest and not candidates.is_empty():best=str(candidates[0].id)
		if best!="" and direct=="" and old!=best:
			var prev:=_find(old);var next:=_find(best)
			if not prev.is_empty() and not next.is_empty() and now-last_selected_time<int(maxf(stabilization_seconds,hint_hold_seconds)*1000.) and float(next.score)-float(prev.score)<.08*selection_sensitivity:best=old
	if manual_id!="":
		if _find(manual_id).is_empty():manual_id=""
		else:best=manual_id
	if best!=old:last_selected_time=now
	current_id=best

func _find(id:String)->Dictionary:
	for c in candidates:
		if c.id==id:return c
	return {}

func select(camera:Camera3D,targets:Dictionary,context_scores:Dictionary={},force:bool=false)->String:
	if not is_instance_valid(camera) or not camera.is_inside_tree():return ""
	var now:=Time.get_ticks_msec()
	var moved:=camera.global_position.distance_squared_to(last_origin)>.04
	var turned:=(-camera.global_basis.z.normalized()).dot(last_forward)<.9998
	if force or moved or turned or now-last_scan>=REFRESH_MS or Engine.get_physics_frames()-last_scan_physics>=4 or (current_id!="" and not _active(targets.get(current_id) as Area3D)):
		_scan(camera,targets,context_scores)
	return current_id

func can_activate(camera:Camera3D,targets:Dictionary,id:String)->bool:
	if id=="" or not targets.has(id) or not _active(targets[id] as Area3D):return false
	var c:=_candidate(camera,id,targets[id],current_id,{})
	if c.is_empty():return false
	var origin:=camera.global_position
	var hit:=_ray(camera,origin,origin-camera.global_basis.z.normalized()*reach_for(id),3,true)
	if not hit.is_empty() and hit.collider==targets[id]:return true
	if not _visible_candidate(camera,c):return false
	return camera.global_position.distance_to(c.visible_point)<=reach_for(id)

func activation_target(camera:Camera3D,targets:Dictionary,context_scores:Dictionary={})->String:
	var id:=select(camera,targets,context_scores,true)
	var c:=_find(id)
	if c.is_empty() or not c.has("visible_point"):return ""
	return id if camera.global_position.distance_to(c.visible_point)<=reach_for(id) else ""

func cycle(camera:Camera3D,targets:Dictionary,step:int=1,context_scores:Dictionary={})->String:
	if not cycle_candidates:return select(camera,targets,context_scores,true)
	_scan(camera,targets,context_scores)
	if candidates.is_empty():return ""
	var index:=-1
	for i in candidates.size():
		if candidates[i].id==current_id:index=i;break
	index=posmod(index+step,candidates.size())
	manual_id=str(candidates[index].id);current_id=manual_id;last_selected_time=Time.get_ticks_msec()
	return current_id
