extends RefCounted
class_name ActionTransaction
# One contact per action, also for delayed animation callbacks.
var next_id:=0
var active_id:=0
var action:Dictionary={}
var contact_done:=false
func begin(kind:String,target:String,held:String)->int:
	if active_id!=0:return 0
	next_id+=1;active_id=next_id;contact_done=false
	action={"kind":kind,"target":target,"held":held};return active_id
func contact(ticket:int)->bool:
	if active_id!=ticket or contact_done:return false
	contact_done=true;return true
func finish(ticket:int)->bool:
	if ticket!=active_id:return false
	active_id=0;action={};contact_done=false;return true
func cancel()->bool:
	if active_id==0:return false
	active_id=0;action={};contact_done=false;return true
