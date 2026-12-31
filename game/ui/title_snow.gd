extends Control
## Capped two-depth ambient flakes. No full-screen shader, lights or 3D physics.
var flakes:=PackedVector3Array()
var points:=PackedVector2Array()
var colors:=PackedColorArray()
var age:=0.
var tick:=0.
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var rng:=RandomNumberGenerator.new();rng.seed=170028
	for i in 36:flakes.append(Vector3(rng.randf(),rng.randf(),rng.randf_range(.15,1.)))
func _process(dt:float)->void:
	age=fmod(age+minf(dt,.1),3600.);tick+=dt
	if tick>=1./24.:queue_redraw();tick=0.
func _draw()->void:
	points.resize(2*flakes.size());colors.resize(flakes.size())
	for i in flakes.size():
		var f:=flakes[i]
		var y:=fposmod(f.y+age*(.023+.048*f.z),1.)
		var x:=fposmod(f.x+age*.012*f.z+.007*sin(age*.46+f.y*11.),1.)
		var a:=.17*f.z*smoothstep(0.,.04,y)*(1.-smoothstep(.94,1.,y))
		points[2*i]=Vector2(x,y)*size;points[2*i+1]=points[2*i]+Vector2(.25,.65+1.15*f.z)
		colors[i]=Color(.86,.91,.98,a)
	draw_multiline_colors(points,colors,1.,true)
