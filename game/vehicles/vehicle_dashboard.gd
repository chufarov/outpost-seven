extends Node3D
class_name VehicleDashboard
## In-world instrument cluster. No viewport, no fake fuel/temperature/RPM.
## GAS is the real smoothed throttle fraction in the traction model.
const PERIOD:=.125
const WIDTH:=.300
const HEIGHT:=.145
var odometer_m:=0.0
var refresh_count:=0
var values:Dictionary={}
var labels:Dictionary={}
var clock:=PERIOD
var power_age:=0.0
var last_power:=false
const ACTIVE:=Color(.70,.94,.96)
const DIM:=Color(.30,.44,.47)
const AMBER:=Color(1.,.72,.27)
func _ready()->void:
	name="InstrumentDisplay"
	# The body artist's physical display aperture. Its local +Z faces the rider.
	position=Vector3(0,.573,.56)
	basis=Basis(Vector3.LEFT,Vector3(0,.588,.809),Vector3(0,.809,-.588)).orthonormalized()
	make_display()
func make_display()->void:
	var glass:=MeshInstance3D.new();glass.name="LCD"
	var quad:=QuadMesh.new();quad.size=Vector2(WIDTH,HEIGHT);glass.mesh=quad
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color(.012,.036,.042);glass.material_override=material;glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(glass)
	add_text("speed",Vector2(-WIDTH*.15,.018),64,.00108)
	add_text("units",Vector2(WIDTH*.28,.018),24,.00090).text="КМ/Ч"
	add_text("gas",Vector2(0,-.024),30,.00080)
	add_text("odo",Vector2(0,-.050),28,.00080)
	add_text("motor",Vector2(-WIDTH*.36,.052),24,.00075)
	add_text("gear",Vector2(-WIDTH*.10,.052),24,.00075)
	add_text("brake",Vector2(WIDTH*.14,.052),24,.00075)
	add_text("lamp",Vector2(WIDTH*.37,.052),24,.00075)
func add_text(id:String,p:Vector2,size:int,metre:float)->Label3D:
	var l:=Label3D.new();l.name=id;l.position=Vector3(p.x,p.y,.0015);l.pixel_size=metre;l.font_size=size;l.outline_size=0;l.modulate=ACTIVE;l.no_depth_test=false;l.double_sided=false;l.shaded=false;l.alpha_cut=Label3D.ALPHA_CUT_DISABLED;l.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;l.render_priority=1;add_child(l);labels[id]=l;return l
func assign(id:String,value:String,tint:Color)->void:
	var label:Label3D=labels[id]
	if label.text!=value:label.text=value
	if label.modulate!=tint:label.modulate=tint
func integrate_distance(speed:float,dt:float)->void:
	# Planar speed is measured by the rigid-body solver. Integration, rather
	# than transform differences, never adds a teleport/load displacement.
	if is_finite(speed) and speed>.05 and is_finite(dt) and dt>0.:
		odometer_m+=speed*dt
func restore_distance(value:float)->void:
	odometer_m=value;clock=PERIOD
func tick(dt:float,sled:Node)->void:
	var power:bool=sled.ignition or sled.engine_on
	if power and not last_power:power_age=0.;clock=PERIOD
	elif power:power_age+=dt
	if power!=last_power:clock=PERIOD
	last_power=power
	clock+=dt
	if clock<PERIOD:return
	clock=fmod(clock,PERIOD);refresh_count+=1
	var speed:=maxi(0,roundi(sled.speed_ms*3.6))
	var gas:=roundi(clampf(sled.throttle,0.,1.)*100.)
	var braking:bool=sled.parking or sled.brake_target>.05
	values={"speed_kmh":speed,"throttle_percent":gas,"odometer_m":odometer_m,"reverse":sled.reverse,"brake":braking,"parking":sled.parking,"lights":sled.headlamp_on,"engine":sled.engine_on,"ignition":sled.ignition}
	var color:=ACTIVE if power else DIM
	assign("speed","%02d"%speed,color)
	assign("units","КМ/Ч",color)
	assign("gas","ГАЗ %d%%"%gas,color)
	assign("odo","ПРОБЕГ %.2f КМ"%(odometer_m*.001),color)
	assign("motor","ДВГ" if sled.engine_on else "ВКЛ" if power else "ВЫКЛ",ACTIVE if sled.engine_on else AMBER if power else DIM)
	assign("gear","R" if sled.reverse else "D",AMBER if sled.reverse else color)
	assign("brake","СТОП" if sled.parking else "ТОРМ",AMBER if braking else DIM)
	assign("lamp","СВЕТ",ACTIVE if sled.headlamp_on else DIM)
	# A brief display power-up uses a distinct tint, never synthetic values.
	if power and power_age<.32:assign("units","ПУСК",AMBER)
