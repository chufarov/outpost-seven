extends Node3D
class_name SnowFootprints
const LIMIT:=768
const TILE_CAPACITY:=96
const FADE_START:=90.0
const FADE_END:=720.0
var records:Array=[]
var pool:=SnowImprintBatches.new()
var tiles:Dictionary:
	get:return pool.tiles
var clock:=0.
var tick_elapsed:=0.
var stamp_mesh:Mesh
func _ready()->void:
	pool.setup(self,true,TILE_CAPACITY,24.,FADE_START,FADE_END)
	if not pool.meshes.is_empty():stamp_mesh=pool.meshes[0]
func step(p:Vector3,n:Vector3,forward:Vector3,side:int=0)->void:
	var row:=[p.x,p.y,p.z,n.x,n.y,n.z,forward.x,forward.y,forward.z,side,clock]
	if stamp_mesh==null or not pool.valid_row(row):return
	append_record(row)
func append_record(r:Array)->void:
	if records.size()>=LIMIT:
		var dropped:=records.slice(0,16);records=records.slice(16);pool.remove_rows(dropped)
	var displaced:=pool.append(r)
	if not displaced.is_empty():
		if displaced==r:return
		records.erase(displaced)
	records.append(r)
func transform_for(r:Array)->Transform3D:
	# Effective remaining visible profile (for inspection/tests).
	var t:=pool.position_for(r)
	var factor:=1.-smoothstep(FADE_START,FADE_END,clock-float(r[10]))*.995
	t.basis=t.basis.scaled(Vector3(factor,1.,factor));return t
func tick(dt:float,snow:float)->void:
	if not is_finite(dt) or dt<0.:return
	clock+=dt*clampf(.20+snow,.2,1.3);pool.set_clock(clock);tick_elapsed+=dt
	if tick_elapsed<4.:return
	tick_elapsed=0.
	var drop:=0
	while drop<records.size() and clock-float(records[drop][10])>FADE_END:drop+=1
	if drop>0:
		pool.remove_rows(records.slice(0,drop));records=records.slice(drop)
func snapshot()->Dictionary:return {"version":2,"clock":clock,"records":records.duplicate(true)}
func restore(d:Dictionary)->bool:
	if d.is_empty():records=[];clock=0.;pool.clear();pool.set_clock(clock);return true
	var version:=int(d.get("version",0))
	if version not in [1,2] or not d.get("records") is Array or d.records.size()>LIMIT:return false
	var c=d.get("clock")
	if not (c is float or c is int) or not is_finite(float(c)) or float(c)<0 or float(c)>604800:return false
	var next_clock:=float(c);var restored:Array=[];var previous_time:=0.
	for row in d.records:
		if not row is Array:return false
		var r:Array=row.duplicate()
		if version==1:
			if r.size()!=10:return false
			var birth=r.pop_back();r.append(restored.size()%2);r.append(birth)
		if not pool.valid_row(r) or float(r[10])>next_clock or float(r[10])<previous_time:return false
		previous_time=float(r[10]);restored.append(r)
	pool.clear();records=[];clock=next_clock;tick_elapsed=0.;pool.set_clock(clock)
	for r in restored:append_record(r)
	return true
