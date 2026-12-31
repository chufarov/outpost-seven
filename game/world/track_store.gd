extends Node3D
class_name SnowTrackStore
# Three physical contact chains. New records replace only expired/oldest slots;
# separate skis are preserved through turns, reverse and airborne intervals.
const CAPACITY:=256
const LIMIT:=9000
const SPACING:=.68
const FADE_START:=180.0
const FADE_END:=1200.0
var samples:Array=[]
var tiles:Dictionary:
	get:return pool.tiles
var pool:=SnowImprintBatches.new()
var clock:=0.
var tick_elapsed:=0.
var overwrote:=0
var last:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var valid_last:Array[bool]=[false,false,false]
var last_sled:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
func _ready()->void:
	pool.setup(self,false,CAPACITY,32.,FADE_START,FADE_END)
func emit_sled(sled:OutpostSnowmobile)->void:
	# Two skis + trailing loaded belt (fallback to its forward sensor if rear
	# contact is genuinely lost); never draw on a point with zero load.
	var belt_sensor:=3 if sled.contact_valid[3] else (2 if sled.contact_valid[2] else -1)
	var sensors:=[0,1,belt_sensor]
	var forward:=sled.global_basis.z.normalized()
	for chain in range(3):
		var index:int=sensors[chain]
		if index<0 or not sled.contact_valid[index]:
			continue
		if sled.speed_ms<.25:continue
		var p:Vector3=sled.contact_points[index];var n:Vector3=sled.contact_normals[index]
		if n.y<.3:continue
		var delta:Vector3=p-last[chain]
		if valid_last[chain] and (delta.length_squared()<SPACING*SPACING or (chain==2 and sled.global_position.distance_squared_to(last_sled[chain])<SPACING*SPACING)):continue
		var tangent:=delta.slide(n).normalized() if valid_last[chain] and delta.length_squared()<4. else forward.slide(n).normalized()
		if tangent.length_squared()<.9:continue
		# Align the tread with actual direction of travel, including turning,
		# reverse and lateral slip, rather than projecting the chassis yaw.
		stamp(p,n,tangent,chain)
		last[chain]=p;last_sled[chain]=sled.global_position;valid_last[chain]=true
func stamp(p:Vector3,n:Vector3,forward:Vector3,kind:int)->void:
	var row:=[p.x,p.y,p.z,n.x,n.y,n.z,forward.x,forward.y,forward.z,kind,clock]
	if not pool.valid_row(row):return
	append_row(row)
func append_row(row:Array)->void:
	if samples.size()>=LIMIT:
		var dropped:=samples.slice(0,32);samples=samples.slice(32)
		pool.remove_rows(dropped);overwrote+=dropped.size()
	var displaced:=pool.append(row)
	if not displaced.is_empty():
		if displaced==row:return
		samples.erase(displaced);overwrote+=1
	samples.append(row)
func tick(dt:float,snow:float)->void:
	if not is_finite(dt) or dt<0.:return
	# No snowfall = minimal wind drift; freshly falling snow buries tracks.
	clock+=dt*clampf(.04+snow,.04,1.3);pool.set_clock(clock)
	tick_elapsed+=dt
	if tick_elapsed<4.:return
	tick_elapsed=0.
	var drop:int=0
	while drop<samples.size() and clock-float(samples[drop][10])>FADE_END:drop+=1
	if drop>0:
		pool.remove_rows(samples.slice(0,drop));samples=samples.slice(drop)
func snapshot()->Dictionary:return {"version":2,"clock":clock,"records":samples.duplicate(true)}
func restore(data:Variant)->bool:
	var source:Array
	var next_clock:=0.
	var legacy:=data is Array
	if legacy:source=data
	elif data is Dictionary and int(data.get("version",0))==2 and data.get("records") is Array:
		var c=data.get("clock")
		if not (c is int or c is float) or not is_finite(float(c)) or float(c)<0 or float(c)>604800:return false
		next_clock=float(c);source=data.records
	else:return false
	if source.size()>LIMIT:return false
	var restored:Array=[]
	var previous_time:=0.
	for row in source:
		if not row is Array:return false
		var r:Array=row.duplicate()
		if legacy:
			if r.size()!=10 or not (r[9] is int or r[9] is float) or int(r[9]) not in [0,1]:return false
			# Old saves did not encode which ski. The geometry is identical.
			r[9]=0 if int(r[9])==0 else 2;r.append(0.)
		if not pool.valid_row(r) or float(r[10])>next_clock or float(r[10])<previous_time:return false
		previous_time=float(r[10]);restored.append(r)
	pool.clear();samples=[];clock=next_clock;tick_elapsed=0.;overwrote=0;valid_last=[false,false,false];pool.set_clock(clock)
	for r in restored:append_row(r)
	return true
