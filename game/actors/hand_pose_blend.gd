extends RefCounted
class_name HandPoseBlend
# Authored pose assets provide target transforms; one transition writer per hand.
const Contact=preload("res://actors/hand_surface_contact.gd")
var surface:=Contact.new()
var rig:Skeleton3D
var player:AnimationPlayer
var key:=""
var elapsed:=0.
var duration:=.24
var active:=false
var start_rot:Array[Quaternion]=[]
var goal_rot:Array[Quaternion]=[]
var start_pos:Array[Vector3]=[]
var goal_pos:Array[Vector3]=[]
var delays:PackedFloat32Array=[]
func setup(model:Node)->void:
	if not is_instance_valid(model):return
	player=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	var rigs:=model.find_children("*","Skeleton3D",true,false)
	if not rigs.is_empty():rig=rigs[0] as Skeleton3D
	if not is_instance_valid(rig) or not is_instance_valid(player):return
	surface.setup(model,rig)
	for i in range(rig.get_bone_count()):
		var name:=String(rig.get_bone_name(i));var delay:=0.
		if name.begins_with("Middle"):delay=.012
		elif name.begins_with("Ring"):delay=.025
		elif name.begins_with("Little"):delay=.040
		elif name.begins_with("Thumb"):delay=.018
		delays.append(delay)
func request(action:String,closed:bool,seconds:=.24)->void:
	if not is_instance_valid(rig) or not is_instance_valid(player):return
	if not player.has_animation(action):action="RescueGrip"
	if not player.has_animation(action):return
	var next_key:=action+str(closed)
	if next_key==key:return
	surface.restore_pose()
	key=next_key;active=true;elapsed=0.;duration=maxf(seconds,.10)
	start_rot.clear();goal_rot.clear();start_pos.clear();goal_pos.clear()
	for i in range(rig.get_bone_count()):start_rot.append(rig.get_bone_pose_rotation(i));start_pos.append(rig.get_bone_pose_position(i))
	player.play(action);player.seek(player.get_animation(action).length*.485 if closed else 0.,true);player.pause()
	for i in range(rig.get_bone_count()):
		goal_rot.append(rig.get_bone_pose_rotation(i));goal_pos.append(rig.get_bone_pose_position(i));rig.set_bone_pose_rotation(i,start_rot[i]);rig.set_bone_pose_position(i,start_pos[i])
func tick(dt:float)->void:
	surface.restore_pose()
	if not active or not is_instance_valid(rig):return
	elapsed+=dt
	for i in range(start_rot.size()):
		var t:=clampf((elapsed-delays[i])/maxf(duration-delays[i],.01),0.,1.);t=t*t*(3.-2.*t)
		rig.set_bone_pose_rotation(i,start_rot[i].slerp(goal_rot[i],t));rig.set_bone_pose_position(i,start_pos[i].lerp(goal_pos[i],t))
	if elapsed>=duration:active=false
