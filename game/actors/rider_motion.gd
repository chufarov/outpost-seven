extends RefCounted
class_name RiderMotion
## Original calibrated rider pose. Physics input is visual only, never applies forces.
const SEAT_TOP:=.335
const PELVIS_REST:=.94
const PELVIS_CLEARANCE:=.085
const BOARD_TOP:=-.065
const BOOT_ANKLE_OFFSET:=.082
const BASE_ROOT:=Vector3(0,SEAT_TOP+PELVIS_CLEARANCE-PELVIS_REST,-.28)
var initialized:=false
var last_velocity:=Vector3.ZERO
var last_compression:=0.
var longitudinal:=0.
var lateral:=0.
var vertical:=0.
var sprung:=0.
var turn:=0.
var pitch:=-.64
var roll:=0.
var head_yaw:=0.
var root_offset:=BASE_ROOT
func reset()->void:
	initialized=false;longitudinal=0.;lateral=0.;vertical=0.;sprung=0.;turn=0.;pitch=-.64;roll=0.;head_yaw=0.;root_offset=BASE_ROOT

func sample(s:OutpostSnowmobile,dt:float,look:float)->void:
	var v:=s.linear_velocity
	var compress:float=0.
	for c in s.compression:compress+=c*.25
	if not initialized:last_velocity=v;last_compression=compress;initialized=true
	var acc:=s.global_basis.inverse()*((v-last_velocity)/maxf(dt,.001));last_velocity=v
	var compression_change:float=(compress-last_compression)/maxf(dt,.001);last_compression=compress
	var filter:=1.-exp(-7.*dt)
	longitudinal=lerpf(longitudinal,clampf(acc.z,-12.,12.),filter)
	lateral=lerpf(lateral,clampf(acc.x,-10.,10.),filter)
	vertical=lerpf(vertical,clampf(acc.y,-15.,15.),filter)
	sprung=lerpf(sprung,clampf(compression_change,-2.,2.),1.-exp(-10.*dt))
	turn=lerpf(turn,s.steer,1.-exp(-8.*dt))
	var speed:=clampf(s.speed_ms/12.,0.,1.)
	# Backward inertia on acceleration, forward on braking; turn and lateral load.
	# Limits preserve reachable grip and stable support on the small seat.
	pitch=lerpf(pitch,clampf(-.64+longitudinal*.015-s.throttle*.025-speed*.045,-.78,-.52),filter)
	roll=lerpf(roll,clampf(-turn*.10+lateral*.012,-.12,.12),filter)
	head_yaw=lerpf(head_yaw,clampf(look*.50+turn*.20,-.77,.77),1.-exp(-6.*dt))
	root_offset=BASE_ROOT+Vector3(clampf(-turn*.016-lateral*.0015,-.025,.025),clampf(-vertical*.0008-sprung*.006,-.012,.012),clampf(-longitudinal*.003,-.025,.025))

static func smooth_amount(t:float)->float:
	var x:=clampf(t,0.,1.);return x*x*(3.-2.*x)

static func segment(t:float,start:float,end:float)->float:return smooth_amount((t-start)/maxf(end-start,.001))

# Authored timing: approach, board support, cross the seat, lower to seated pose.
static func mount_root(t:float,origin:Vector3,side:float,end:Vector3)->Vector3:
	var root:Vector3
	var support:=Vector3(side*.63,origin.y-.125,end.z+.055)
	var high:=Vector3(side*.15,maxf(origin.y,end.y)+.20,end.z+.045)
	if t<.24:root=origin.lerp(Vector3(side*.91,origin.y-.085,end.z+.10),segment(t,0.,.24))
	elif t<.46:root=Vector3(side*.91,origin.y-.085,end.z+.10).lerp(support,segment(t,.24,.46))
	elif t<.77:root=support.lerp(high,segment(t,.46,.77))
	else:root=high.lerp(end,segment(t,.77,1.))
	return root

static func board_ankle(side:String)->Vector3:
	# Sled model: boards +/- .42m, .485m top minus .55m model offset.
	return Vector3(.42 if side=="L" else -.42,BOARD_TOP+BOOT_ANKLE_OFFSET+.003,-.18)

static func mount_ankle(t:float,side:String,origin:Vector3,start_yaw:float,mount_side:float)->Vector3:
	var x:float=-.115 if side=="L" else .115
	var ground:=origin+Basis(Vector3.UP,start_yaw)*Vector3(x,.105,0)
	var goal:=board_ankle(side)
	var near:bool=(side=="L" and mount_side>0.) or (side=="R" and mount_side<0.)
	if near:
		var a:=segment(t,.12,.37)
		var p:=ground.lerp(goal,a);p.y+=sin(a*PI)*.18
		return p
	# Lift outside the seat, travel across above the saddle, then lower onto the board.
	# The ankle must be above the seat by at least the sole offset plus clearance.
	var lifted_y:=SEAT_TOP+BOOT_ANKLE_OFFSET+.10
	var high_start:=Vector3(mount_side*.54,lifted_y,goal.z+.04)
	var high_end:=Vector3(goal.x,lifted_y,goal.z)
	if t<.33:return ground
	if t<.54:return ground.lerp(high_start,segment(t,.33,.54))
	if t<.75:return high_start.lerp(high_end,segment(t,.54,.75))
	return high_end.lerp(goal,segment(t,.75,.86))
