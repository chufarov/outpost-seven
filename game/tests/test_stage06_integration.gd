extends SceneTree
var count:=0
var failed:=0
func check(ok:bool,what:String)->void:
	count+=1
	if ok:print("PASS ",what)
	else:failed+=1;push_error("FAIL "+what)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var c=g.cabin
	check(c.stage06_hand_preview,"preview enabled explicitly")
	var shelf=c.objects.glove_r.find_child("PanelSet_03_Sleeve",true,false)
	check(shelf!=null and not shelf.visible,"shelf has glove only")
	var held=g.departure.gear_glove.find_child("PanelSet_03_Sleeve",true,false)
	check(held!=null and held.visible,"first-person complete sleeve")
	g.departure.gear.slots.glove_r="worn";g.departure.refresh()
	check(g.departure.gear_glove.visible and not g.hand.get_node("hand_right").visible,"no doubled bare hand or sleeve")
	var right=g.departure.ride_hands[0]
	check(right.position.x<0 and right.find_child("PanelSet_01_Glove",true,false)!=null,"new right glove on actual driver's right")
	var cut=right.find_child("PanelSet_03_Sleeve",true,false)
	check(cut!=null and not cut.visible,"no disembodied sleeve on sled")
	var left=g.departure.ride_hands[1]
	check(left.find_child("PanelSet_01_Glove",true,false)==null,"left glove unchanged")
	g.departure.gear.slots.glove_r="rack";g.departure.refresh()
	check(not g.departure.gear_glove.visible and g.hand.get_node("hand_right").visible,"original bare hand restored on removal")
	print("OUTPOST_STAGE06_INTEGRATION_QA ",count-failed,"/",count)
	await g.shutdown(1 if failed else 0)
