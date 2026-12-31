extends RefCounted
class_name ValleySurface
var route:Array[Vector3]=[]
var cumulative:Array[float]=[]
var length:=0.0
var sculpt_features:Array[PackedFloat64Array]=[]
var drift_grid:Array=[]
var drift_origin:=Vector2.ZERO
var drift_last:=Vector2.ZERO
const DRIFT_STEP:=3.0
var knots_z:=[-100.,60.,180.,365.,575.,790.,825.,850.,1050.]
var knots_y:=[-.68,-.68,-8.,-19.,-30.,-35.,-36.1,-37.,-37.]
func _init()->void:
	var raw=JSON.parse_string(FileAccess.get_file_as_string("res://data/valley_route.json"));if not raw is Dictionary:return
	for p in raw.points:
		var q:=Vector3(float(p[0]),float(p[1]),float(p[2]));if not route.is_empty():length+=route.back().distance_to(q)
		route.append(q);cumulative.append(length)
	var landforms=JSON.parse_string(FileAccess.get_file_as_string("res://data/stage18_landforms.json"))
	if landforms is Dictionary:
		for f in landforms.get("features",[]):
			if not f is Array or f.size()!=6:continue
			var angle:=deg_to_rad(float(f[4]))
			sculpt_features.append(PackedFloat64Array([float(f[0]),float(f[1]),1./float(f[2]),1./float(f[3]),cos(angle),sin(angle),float(f[5])]))
	var drifts=JSON.parse_string(FileAccess.get_file_as_string("res://data/stage34_snowdrifts.json"))
	if drifts is Dictionary and drifts.get("grid_step_m")==DRIFT_STEP:
		drift_grid=drifts.heights_mm
		drift_origin=Vector2(drifts.x0,drifts.z0)
		drift_last=drift_origin+DRIFT_STEP*Vector2(drift_grid[0].size()-1,drift_grid.size()-1)
# Offsets sampled from the actual two triangles of a 3 m cell, not a bilinear
# patch. Keep pre-existing placement within the same error of its raycast.
func snowdrift_height(x:float,z:float)->float:
	if x<=drift_origin.x or z<=drift_origin.y or x>=drift_last.x or z>=drift_last.y:return 0.
	var u:float=(x-drift_origin.x)/DRIFT_STEP;var v:float=(z-drift_origin.y)/DRIFT_STEP
	var a:=floori(u);var b:=floori(v);u-=a;v-=b
	var h00:float=drift_grid[b][a];var h11:float=drift_grid[b+1][a+1]
	if u>=v:return .001*((1.-u)*h00+(u-v)*float(drift_grid[b][a+1])+v*h11)
	return .001*((1.-v)*h00+(v-u)*float(drift_grid[b+1][a])+u*h11)
func near_height(x:float,z:float)->float:
	return -.68+minf(1,Vector2(x,z).length()/15)*(.45*sin(x*.15)*cos(z*.13)+.2*sin(z*.25))
func nearest(p:Vector3)->Dictionary:
	var best:=INF;var index:=0;var progress:=0.;var nearest_point:=Vector3.ZERO
	for i in range(route.size()-1):
		var a:=Vector2(route[i].x,route[i].z);var b:=Vector2(route[i+1].x,route[i+1].z);var ab:=b-a;var q:=Vector2(p.x,p.z);var factor:=clampf((q-a).dot(ab)/maxf(ab.length_squared(),.00001),0,1);var distance:=q.distance_squared_to(a+ab*factor)
		if distance<best:best=distance;index=i;progress=lerpf(cumulative[i],cumulative[i+1],factor);nearest_point=route[i].lerp(route[i+1],factor)
	return {"distance":sqrt(best),"index":index,"progress":progress,"point":nearest_point}
func landform_height(x:float,z:float,dist:float)->float:
	# Leave the complete navigable route, original house and rescue lake intact.
	# Author-authored oriented lobes, exactly mirrored by build_stage18_valley.py.
	if dist<=7. or z<=80. or z>=820.:return 0.
	var result:=0.
	for f in sculpt_features:
		var dx:=x-f[0];var dz:=z-f[1]
		var u:float=(dx*f[4]+dz*f[5])*f[2];var v:float=(-dx*f[5]+dz*f[4])*f[3]
		result+=f[6]*exp(-(u*u+v*v))
	return result*smoothstep(7.,22.,dist)*smoothstep(80.,115.,z)*(1.-smoothstep(770.,820.,z))
func height_at(x:float,z:float,with_snowdrifts:=true)->float:
	var baseline:float=knots_y.back()
	if z<=knots_z[0]:baseline=knots_y[0]
	else:
		for i in range(knots_z.size()-1):
			if z<=knots_z[i+1]:baseline=lerpf(knots_y[i],knots_y[i+1],(z-knots_z[i])/(knots_z[i+1]-knots_z[i]));break
	var dist:float=nearest(Vector3(x,0,z)).distance;var rim:=clampf((maxf(absf(x),absf(z))-60)/18,0,1);var off:=clampf((dist-5)/35,0,1)
	var shape:=4.5*sin(x*.027+z*.008)*cos(z*.013)+13*exp(-((x-185)**2+(z-100)**2)/8600)+25*exp(-((x+180)**2+(z-420)**2)/8200)+20*exp(-((x-210)**2+(z-650)**2)/10000)
	var lake:=clampf((850-z)/25,0,1)
	return near_height(x,z)*(1-rim)+(baseline+off*shape*lake+landform_height(x,z,dist))*rim+(snowdrift_height(x,z) if with_snowdrifts else 0.)
func position_at(s:float)->Vector3:
	if route.is_empty():return Vector3.ZERO
	for i in range(cumulative.size()-1):
		if s<=cumulative[i+1]:return route[i].lerp(route[i+1],clampf((s-cumulative[i])/maxf(.001,cumulative[i+1]-cumulative[i]),0,1))
	return route.back()
func grip_at(p:Vector3)->float:
	return lerpf(1.0,.62,clampf((float(nearest(p).distance)-2.5)/4.0,0,1))
