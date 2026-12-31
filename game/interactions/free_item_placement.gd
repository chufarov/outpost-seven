extends RefCounted
class_name FreeItemPlacement
## Ordinary item ownership remains in MorningState. One collision proxy and the
## original visual/interaction target per displaced item; no cloned gameplay nodes.
const ITEMS := {
	"mug": [Vector3(.138,.105,.099),Vector3(.0195,.0525,0),.32],
	"jug": [Vector3(.192,.149,.146),Vector3(.02275,.0745,0),.80],
	"spoon": [Vector3(.044,.022,.205),Vector3(0,.009,.0695),.05],
	"paper": [Vector3(.132,.060,.132),Vector3(0,.03,0),.02],
	"holder": [Vector3(.239,.065,.150),Vector3(.04425,.0325,0),.25],
	"mic": [Vector3(.073,.078,.050),Vector3(0,.039,.004),.16],
}
const FREE_SLOTS := ["surface","floor"]
const RANGE := 2.15
const SUPPORT_LAYER := 32 # accurate furniture top only; no player collision
const ITEM_LAYER := 16 # no interaction with CharacterBody, never launches player
const NORMAL_MIN := .94
var game
var proxies: Dictionary = {}
var rotations: Dictionary = {}
var moving: Dictionary = {}
var yaw := 0.
var preview_enabled := true
var ghost: Node3D
var ghost_id := ""
var ghost_material: StandardMaterial3D
var candidate: Dictionary = {}
var timer := 0.

func setup(owner) -> void:
	game=owner
	ghost=Node3D.new();ghost.name="PlacementPreview";game.cabin.add_child(ghost);ghost.hide()
	ghost_material=StandardMaterial3D.new()
	ghost_material.albedo_color=Color(.47,.80,.83,.37)
	ghost_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.no_depth_test=false
	# Authored tabletop geometry tops; old body colliders are deliberately
	# coarse for locomotion. Thin support bodies preserve the visible heights
	# for small props without changing the walking collision mask.
	add_support(Vector3(2.03,.94,-1.92),Vector3(4.05,.08,.72))
	add_support(Vector3(-2.66,.78,1.37),Vector3(1.55,.075,.70))
	add_support(Vector3(-1.92,.66,-1.95),Vector3(.52,.06,.59))
	add_support(Vector3(3.2,.43,.25),Vector3(1.2,.10,.46))
	for y in [1.50,1.84,2.18]:add_support(Vector3(.64,y,-2.0),Vector3(1.08,.055,.43))
	if not InputMap.has_action("drop"):
		InputMap.add_action("drop")
	if InputMap.action_get_events("drop").is_empty():
		var key:=InputEventKey.new();key.physical_keycode=KEY_G;InputMap.action_add_event("drop",key)

func add_support(pos:Vector3,size:Vector3) -> void:
	var b:=StaticBody3D.new();b.name="PlacementSupport";b.collision_layer=SUPPORT_LAYER;b.collision_mask=0
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c)
	game.cabin.add_child(b);b.position=pos

func resolve(kind:String,_id:String) -> String:
	var id:String=game.state.held
	if not ITEMS.has(id):return ""
	if kind=="drop":return "free_drop"
	if kind!="place":return ""
	if probe(id).is_empty():return "!Нет свободной устойчивой поверхности. G — отпустить."
	return "free_place"

func rotate(step:float) -> void:
	yaw=wrapf(yaw+step*PI/12.,-PI,PI)
	timer=.1

func hint(_target:String) -> String:
	if not ITEMS.has(game.state.held):return ""
	return ("F — поставить · " if not candidate.is_empty() else "")+"Колесо — повернуть · G — отпустить"

func ray(a:Vector3,b:Vector3,mask:int=1|SUPPORT_LAYER) -> Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(a,b,mask,[game.player.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(q)

func bounds(id:String,origin:Vector3,basis:Basis) -> AABB:
	var d:Array=ITEMS[id]
	var size:Vector3=d[0];var center:Vector3=d[1]
	return Transform3D(basis,origin)*AABB(center-size*.5,size)

func occupied(id:String,origin:Vector3,basis:Basis) -> bool:
	var a:=bounds(id,origin,basis).grow(.004)
	for other in ITEMS:
		if other==id or game.state.slots[other] in ["hand","inside"]:continue
		var obj:Node3D=game.cabin.objects[other]
		if a.intersects(bounds(other,obj.global_position,obj.global_basis)):return true
	# Existing station hardware is not represented by gameplay colliders.
	for key in ["jar","brewer","radio_station","alarm","map"]:
		var o:Node3D=game.cabin.objects[key]
		var size:Vector3= {"jar":Vector3(.13,.25,.13),"brewer":Vector3(.36,.43,.33),"radio_station":Vector3(.30,.22,.20),"alarm":Vector3(.16,.16,.12),"map":Vector3(.45,.02,.30)}[key]
		if a.intersects(AABB(o.global_position+Vector3(-size.x*.5,0,-size.z*.5),size)):return true
	return false

func probe(id:String) -> Dictionary:
	if not ITEMS.has(id):return {}
	var eye:Camera3D=game.player.camera
	var hit:=ray(eye.global_position,eye.global_position-eye.global_basis.z*RANGE,1|SUPPORT_LAYER|ITEM_LAYER)
	if hit.is_empty() or hit.normal.dot(Vector3.UP)<NORMAL_MIN:return {}
	if hit.collider is RigidBody3D:return {} # don't stack on movable objects
	var d:Array=ITEMS[id];var size:Vector3=d[0];var center:Vector3=d[1]
	var basis:=Basis(Vector3.UP,yaw)
	# Support both the actual center of mass and corners of the broad bounding
	# footprint, avoiding placements hanging off countertops and ledges.
	var floor:Vector3=hit.position
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var foot:Vector3=floor+basis*Vector3(sx*size.x*.42,0,sz*size.z*.42)
			var support:=ray(foot+Vector3.UP*.075,foot-Vector3.UP*.075,1|SUPPORT_LAYER)
			if support.is_empty() or support.normal.dot(Vector3.UP)<NORMAL_MIN or absf(support.position.y-floor.y)>.025:return {}
	var origin:=floor-basis*Vector3(center.x,center.y-size.y*.5,center.z)+Vector3.UP*.012
	if occupied(id,origin,basis):return {}
	var shape:=BoxShape3D.new();shape.size=size-Vector3.ONE*.003
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(basis,origin+basis*center);q.collision_mask=1|SUPPORT_LAYER|ITEM_LAYER|4;q.margin=.001
	if not game.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return {}
	return {"pos":origin,"basis":basis}

func commit(act:String,_target:String) -> bool:
	var id:String=game.state.held
	if not ITEMS.has(id):return false
	var d:Array=ITEMS[id]
	var pos:Vector3;var basis:=Basis(Vector3.UP,yaw)
	if act=="free_place":
		var p:=probe(id)
		if p.is_empty():game.message("Поверхность изменилась. Предмет остаётся в руке.");return false
		pos=p.pos;basis=p.basis
		game.put("surface",pos)
	elif act=="free_drop":
		# Release near the hand, but sweep from eye to center using the full
		# item collision volume; never spawn it through the front wall.
		var camera:Camera3D=game.player.camera
		var center:Vector3=d[1];var size:Vector3=d[0]
		var from:Vector3=camera.global_position
		var direction:Vector3=-camera.global_basis.z
		var shape:=BoxShape3D.new();shape.size=size
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(basis,from);q.motion=direction*.72;q.collision_mask=1|SUPPORT_LAYER|ITEM_LAYER;q.margin=.015
		var fractions:PackedFloat32Array=game.get_world_3d().direct_space_state.cast_motion(q)
		if fractions.size()<2 or fractions[0]<.35:game.message("Отойдите от препятствия.");return false
		var release:=from+direction*.72*maxf(0.,fractions[0]-.04)
		q.transform.origin=release;q.motion=Vector3.ZERO
		if not game.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():game.message("Нет свободного места для отпускания.");return false
		pos=release-basis*center
		game.put("floor",pos)
	else:return false
	rotations[id]=basis.get_euler()
	moving[id]=act=="free_drop"
	ensure_proxy(id,pos,basis,act=="free_drop")
	if act=="free_drop":
		var rb:RigidBody3D=proxies[id]
		rb.linear_velocity=-game.player.camera.global_basis.z*.75+Vector3.DOWN*.15
	game.state.once("freely_placed" if act=="free_place" else "item_released")
	candidate={};ghost.hide()
	return true

func ensure_proxy(id:String,origin:Vector3,basis:Basis,live:bool) -> void:
	remove_proxy(id)
	var d:Array=ITEMS[id];var rb:=RigidBody3D.new()
	rb.name="FreeItem_"+id;rb.mass=float(d[2]);rb.collision_layer=ITEM_LAYER;rb.collision_mask=1|SUPPORT_LAYER|ITEM_LAYER
	rb.continuous_cd=true;rb.can_sleep=true;rb.linear_damp=.25;rb.angular_damp=.8
	var material:=PhysicsMaterial.new();material.friction=.82;material.bounce=.14;rb.physics_material_override=material
	var shape:=BoxShape3D.new();shape.size=d[0]
	var col:=CollisionShape3D.new();col.shape=shape;rb.add_child(col)
	rb.freeze=not live
	game.cabin.add_child(rb);rb.global_transform=Transform3D(basis,origin+basis*Vector3(d[1]));proxies[id]=rb

func remove_proxy(id:String) -> void:
	if not proxies.has(id):return
	var rb:RigidBody3D=proxies[id];rb.collision_layer=0;rb.collision_mask=0;rb.queue_free();proxies.erase(id)

func refresh() -> void:
	for id in ITEMS:
		if game.state.slots[id] not in FREE_SLOTS:
			remove_proxy(id);rotations.erase(id);moving.erase(id);continue
		var obj:Node3D=game.cabin.objects[id]
		var rotation:Vector3=rotations.get(id,Vector3.ZERO)
		if not proxies.has(id):ensure_proxy(id,obj.global_position,Basis.from_euler(rotation),bool(moving.get(id,false)))
		sync_item(id)
	if game.state.held!=ghost_id:ghost.hide()

func sync_item(id:String) -> void:
	var rb:RigidBody3D=proxies[id];var obj:Node3D=game.cabin.objects[id]
	var basis:=rb.global_basis.orthonormalized()
	var pos:=rb.global_position-basis*Vector3(ITEMS[id][1])
	obj.global_transform=Transform3D(basis,pos)
	game.state.transforms[id]=[pos.x,pos.y,pos.z];rotations[id]=basis.get_euler()
	moving[id]=not rb.freeze and not rb.sleeping

func tick(dt:float) -> void:
	for id in proxies.keys():
		var rb:RigidBody3D=proxies[id]
		if not rb.freeze:
			if rb.global_position.y< -45 or absf(rb.global_position.x)>1450 or absf(rb.global_position.z)>1450:
				remove_proxy(id)
				var p:Vector3=game.initial_positions[id]
				# Recovery is deterministic, ordinary initial location; no duplicate.
				var slot:String={"mug":"cupboard","jug":"counter","spoon":"counter","paper":"shelf","mic":"radio","holder":"brewer"}[id]
				game.state.slots[id]=slot;game.state.transforms.erase(id);rotations.erase(id);moving.erase(id)
				game.refresh();game.message("Потерянный предмет возвращён на исходное место.")
			else:
				sync_item(id)
				if rb.sleeping:rb.freeze=true
	timer+=dt
	if timer<.08:return
	timer=0.
	var id:String=game.state.held
	if not ITEMS.has(id) or game.paused or game.map_open or game.inspecting or game.tx.active_id!=0 or game.departure.riding:
		candidate={};ghost.hide();return
	candidate=probe(id)
	if candidate.is_empty() or not preview_enabled:ghost.hide();return
	if ghost_id!=id:build_ghost(id)
	ghost.global_transform=Transform3D(candidate.basis,candidate.pos);ghost.show()

func build_ghost(id:String) -> void:
	for old in ghost.get_children():ghost.remove_child(old);old.queue_free()
	ghost_id=id
	var obj:Node3D=game.cabin.objects[id]
	append_ghost_meshes(obj,obj)

func append_ghost_meshes(node:Node,root:Node3D) -> void:
	if node is MeshInstance3D and node.mesh!=null and node.visible:
		var mesh:=MeshInstance3D.new();mesh.mesh=node.mesh;mesh.material_override=ghost_material;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.add_child(mesh);mesh.transform=root.global_transform.affine_inverse()*node.global_transform
	for child in node.get_children():append_ghost_meshes(child,root)

func snapshot() -> Dictionary:
	var records:Dictionary={}
	for id in proxies:
		sync_item(id);var r:Vector3=rotations[id];var rb:RigidBody3D=proxies[id]
		var v:=rb.linear_velocity;var w:=rb.angular_velocity
		records[id]={"rotation":[r.x,r.y,r.z],"moving":moving[id],"velocity":[v.x,v.y,v.z],"angular":[w.x,w.y,w.z]}
	return {"version":1,"items":records,"preview":preview_enabled}

func valid_vec(v,limit:float) -> bool:
	if not v is Array or v.size()!=3:return false
	for n in v:
		if not (n is float or n is int) or not is_finite(float(n)) or absf(float(n))>limit:return false
	return true

func restore(data:Dictionary) -> bool:
	# Legacy saves have no free items and need no added state.
	var records=data.get("items",{})
	if not records is Dictionary:return false
	for id in records:
		if not ITEMS.has(id) or game.state.slots[id] not in FREE_SLOTS:return false
		var rec=records[id]
		if not rec is Dictionary or not valid_vec(rec.get("rotation"),PI+.01) or not valid_vec(rec.get("velocity"),60) or not valid_vec(rec.get("angular"),100) or not rec.get("moving") is bool:return false
	for id in ITEMS:
		if game.state.slots[id] in FREE_SLOTS and (not records.has(id) or not game.state.transforms.has(id)):return false
	for id in proxies.keys():remove_proxy(id)
	rotations.clear();moving.clear();preview_enabled=bool(data.get("preview",true));ghost.hide()
	for id in records:
		var rec:Dictionary=records[id];var r:Array=rec.rotation;var p:Array=game.state.transforms[id]
		rotations[id]=Vector3(r[0],r[1],r[2]);moving[id]=rec.moving
		ensure_proxy(id,Vector3(p[0],p[1],p[2]),Basis.from_euler(rotations[id]),rec.moving)
		if rec.moving:
			var rb:RigidBody3D=proxies[id];var v:Array=rec.velocity;var w:Array=rec.angular
			rb.linear_velocity=Vector3(v[0],v[1],v[2]);rb.angular_velocity=Vector3(w[0],w[1],w[2])
	return true
