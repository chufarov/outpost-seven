extends SceneTree
# Rescue is nested under the existing save file. Exercise real v1 payloads and
# the same JSON number conversion as a disk save without mutating user://.
var passed:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:passed+=1;print("PASS ",label)
	else:push_error(label)
func json_roundtrip(d:Dictionary)->Dictionary:return JSON.parse_string(JSON.stringify(d))
func _init()->void:
	var r:=OutpostLakeRescue.new()
	var old:={"version":1,"stage":r.AIM,"pulls":0,"attempts":1,"missed":1,"team_time":0,"events":["throw_missed"]}
	check(r.restore(json_roundtrip(old)) and r.retrieval_steps==-1 and r.flight_time==0. and r.stage==r.AIM and r.attempts==1,"v1 missed AIM remains prepared, no invented retrieval")
	old.stage=r.PULL;old.pulls=3;old.attempts=2
	check(r.restore(json_roundtrip(old)) and r.stage==r.PULL and r.pulls==3,"v1 successful pull keeps its original numeric stage and progress")
	old.stage=r.COMPLETE;old.pulls=r.PULL_STEPS
	check(r.restore(json_roundtrip(old)) and r.can_return(),"completed v1 still unlocks return")
	var mid:={"version":2,"stage":r.AIM,"pulls":0,"attempts":2,"missed":1,"team_time":0.0,"events":["throw_attempt"],
		"line":{"remaining":0.7,"from":[28.0,-35.0,839.0],"to":[35.0,-36.0,845.0],"hit":false,"retrieval":-1,"stroke":0.0}}
	check(r.restore(json_roundtrip(mid)) and is_equal_approx(r.flight_time,.7) and r.flight_to==Vector3(35,-36,845),"v2 trajectory round trip")
	mid.line.remaining=0.;mid.missed=2;mid.line.retrieval=2;mid.line.stroke=.17
	check(r.restore(json_roundtrip(mid)) and r.retrieval_steps==2 and is_equal_approx(r.stroke_time,.17),"v2 partial stroke round trip")
	var good:=r.snapshot()
	for kv in [["remaining",-1.],["remaining",1.3],["remaining",.2],["from",[1,"x",3]],["to",[0,0,9999]],["hit",true],["retrieval",4],["retrieval",1.3],["stroke",.31],["stroke",-1.]]:
		var bad:Dictionary=mid.duplicate(true);bad.line[kv[0]]=kv[1]
		check(not r.restore(json_roundtrip(bad)) and r.snapshot()==good,"reject invalid %s=%s without mutating state"%[kv[0],str(kv[1])])
	for kv in [["stage",r.PREPARE],["version",3],["version",2.5],["events",[true]]]:
		var bad:Dictionary=mid.duplicate(true);bad[kv[0]]=kv[1]
		check(not r.restore(json_roundtrip(bad)) and r.snapshot()==good,"reject invalid %s=%s without mutating state"%[kv[0],str(kv[1])])
	check(r.restore({}) and r.stage==r.LOCATE and r.flight_time==0. and r.retrieval_steps==-1 and r.stroke_time==0.,"legacy missing rescue data resets safely")
	print("STAGE25_RESCUE_SAVE ",passed,"/",checks)
	quit(0 if passed==checks else 1)
