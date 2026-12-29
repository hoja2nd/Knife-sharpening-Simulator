extends "res://workshop.gd"

const Cuttable = preload("res://cuttable.gd")
const Visitor = preload("res://visitor.gd")
const SAMPLE_POINTS = [
	Vector3(-1.05,1.025,-2.44),Vector3(-4.78,1.592,1.65),
	Vector3(-2.97,0.99,2.48),Vector3(4.31,0.058,-7.82)
]
const BENCH_STONE = Vector3(0,1.075,-2.65)
const CHARGE_TIME = 1.0
const DROP_TIME = 0.18
const SWING_TIME = 0.36
const PROP_DATA = {
	"stool":["의자",Vector3(0.44,0.46,0.44),3.6],
	"jug":["물 주전자",Vector3(0.23,0.21,0.16),0.8],
	"vase":["꽃병",Vector3(0.2,0.31,0.2),1.3],
	"plant":["화분",Vector3(0.44,0.58,0.44),4.2],
	"coffee":["탁자",Vector3(0.6,0.39,1.2),8.5],
	"pan":["프라이팬",Vector3(0.19,0.05,0.45),1.1],
	"kettle":["주전자",Vector3(0.28,0.31,0.23),1.6],
	"apple":["사과 장식",Vector3(0.13,0.12,0.13),0.18]
}
var held: Node3D
var loose := []
var pieces := []
var bodies := []
var blocks := {}
var props := {}
var carried: RigidBody3D
var carry_distance := 0.95
var carry_basis := Basis.IDENTITY
var focus_item: Node3D
var charge := -1.0
var swing := 0.0
var swing_contact := false
var arrival := 0.0
var departing := false
var visitor: Node
var game = preload("res://economy.gd").new()
var ui = preload("res://screen.gd").new()
var mode := "walk"
var test_mode := false
var walk_time := 0.0
var sounds = preload("res://effects.gd").new()
var player: CharacterBody3D
var box_position := Vector3(4.64,0.24,-5.9)

func save():
	if test_mode:
		return
	record_positions()
	if not game.save():
		ui.notify("저장 실패 · 저장 공간을 확인하세요")

func play(id: String):
	if not test_mode:
		sounds.sound(id,game.state.volume)

func add_body(pos: Vector3, size: Vector3, mass: float, label := "") -> RigidBody3D:
	var body = RigidBody3D.new()
	add_child(body)
	body.position = pos
	body.mass = mass
	body.collision_layer = 2
	body.collision_mask = 3
	body.continuous_cd = true
	body.linear_damp = 0.45
	body.angular_damp = 1.6
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.85
	body.physics_material_override.bounce = 0.1
	body.set_meta("home",body.transform)
	if label:
		body.set_meta("label",label)
	if size != Vector3.ZERO:
		collider(body,Vector3.ZERO,size)
	bodies.append(body)
	return body

func setup_physics():
	player = CharacterBody3D.new()
	add_child(player)
	var capsule = CapsuleShape3D.new()
	capsule.height = 1.78
	capsule.radius = 0.25
	var hitbox = CollisionShape3D.new()
	player.add_child(hitbox)
	hitbox.shape = capsule
	hitbox.position.y = 0.91
	player.collision_layer = 4
	player.collision_mask = 3
	player.floor_snap_length = 0.16
	for name in furniture:
		var item = furniture[name]
		var data = PROP_DATA[name]
		var size = data[1]
		var body = add_body(item.global_position+Vector3.UP*size.y/2,size,data[2],data[0])
		body.rotation = item.global_rotation
		body.set_meta("home",body.transform)
		item.reparent(body)
		item.position = Vector3.DOWN*size.y/2
		item.rotation = Vector3.ZERO
		if name == "pan":
			item.position.z = 0.12
		props[name] = body
	visitor = Visitor.new()
	add_child(visitor)
	visitor.setup(self)

func transform_data(body: RigidBody3D) -> Array:
	var p = body.position
	var r = body.rotation
	return [p.x,p.y,p.z,r.x,r.y,r.z,body.has_meta("stuck")]

func restore(body: RigidBody3D, data: Array):
	if data.size()<6:
		return
	body.position = Vector3(data[0],data[1],data[2])
	body.rotation = Vector3(data[3],data[4],data[5])
	if data.size()>6 and data[6]:
		body.freeze = true
		body.set_meta("stuck",true)

func record_positions():
	for key in props:
		game.state.placements[key] = transform_data(props[key])
	for id in blocks:
		game.state.placements["stone"+str(id)] = transform_data(blocks[id])
	if parcel:
		game.state.placements["parcel"] = transform_data(parcel)
	for item in loose:
		item.knife.place = transform_data(item.node)
	for piece in pieces:
		if piece.fresh:
			game.state.placements["sample"+str(piece.kind)] = transform_data(piece.get_parent())

func remove_body(body: RigidBody3D):
	if carried == body:
		carried = null
	if focus_item == body:
		focus_item = null
	bodies.erase(body)
	body.queue_free()

func populate():
	for body in bodies.duplicate():
		if body not in props.values():
			remove_body(body)
	loose.clear()
	pieces.clear()
	blocks.clear()
	parcel = null
	carried = null
	focus_item = null
	for name in props:
		reset_body(props[name])
		restore(props[name],game.state.placements.get(name,[]))
	for id in game.state.stones:
		var block = make_stone(id)
		restore(block,game.state.placements.get("stone"+str(id),[]))
	stone = blocks[game.state.stone]
	for k in game.state.knives:
		if k.has("place"):
			var entry = make_knife(k,Vector3.ZERO)
			restore(entry.node,k.place)
	if not game.state.orders.is_empty():
		deliver()
		restore(parcel,game.state.placements.get("parcel",[]))
	fill_samples()
	visitor.spawn()
	update_hand()

func make_stone(id: int) -> RigidBody3D:
	var position = BENCH_STONE if id == game.state.stone else Vector3(-5.56,1.55,-1.7-id*0.42)
	var body = add_body(position,Vector3(0.285,0.046,0.12),1.2)
	body.set_meta("stone_id",id)
	body.set_meta("home",body.transform)
	box(body,Vector3.ZERO,Vector3(0.285,0.046,0.12),Color(DATA.stones[id].color).lightened(0.28).to_html(),"grit")
	blocks[id] = body
	return body

func mount_stone(id: int):
	if id not in blocks:
		make_stone(id)
	if carried and carried.has_meta("stone_id"):
		drop_object()
	if id != game.state.stone:
		var old = blocks[game.state.stone]
		reset_body(old)
		old.position = Vector3(-5.56,1.55,-1.7-game.state.stone*0.42)
	stone = blocks[id]
	reset_body(stone)
	stone.position = BENCH_STONE
	stone.rotation = Vector3.ZERO
	game.state.stone = id
	record_positions()

func deliver():
	if parcel:
		return
	parcel = add_body(box_position,Vector3(0.48,0.43,0.64),2.6,"택배 상자")
	prop(parcel,"box",Vector3.DOWN*0.215,1.25,0.0)

func unpack():
	if not parcel:
		return
	var count = game.state.orders.size()
	game.unpack()
	remove_body(parcel)
	parcel = null
	game.state.placements.erase("parcel")
	for id in game.state.stones:
		if id not in blocks:
			make_stone(id)
	fill_samples()
	save()
	ui.walk()
	ui.notify("택배 %d개 수령   ·   I  보관함" % count)
	play("cash")

func fill_samples():
	for id in DATA.materials.size():
		if game.state.materials[id] == 0 or pieces.any(func(p): return p.kind == id and p.fresh):
			continue
		var piece = Cuttable.new()
		piece.build(id)
		piece.position = SAMPLE_POINTS[id]
		if id == 2:
			piece.rotation.x = PI/2
		if id == 3:
			piece.rotation.y = PI/2
		var body = attach_piece(piece)
		restore(body,game.state.placements.get("sample"+str(id),[]))

func attach_piece(piece) -> RigidBody3D:
	var body = add_body(piece.position,Vector3.ZERO,maxf(0.06,piece.volume*280))
	body.rotation = piece.rotation
	body.set_meta("home",body.transform)
	body.add_child(piece)
	piece.position = Vector3.ZERO
	piece.rotation = Vector3.ZERO
	var shape = CollisionShape3D.new()
	shape.shape = piece.mesh.create_convex_shape()
	body.add_child(shape)
	body.linear_velocity = piece.velocity
	body.set_meta("piece",piece)
	pieces.append(piece)
	return body

func reset_body(body: RigidBody3D):
	body.freeze = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.transform = body.get_meta("home")
	body.sleeping = false
	body.remove_meta("stuck")

func recover_objects():
	if carried:
		drop_object()
	for body in bodies:
		if not body.has_meta("knife"):
			reset_body(body)
			if body.has_meta("stone_id"):
				body.position = Vector3(-5.56,1.55,-1.7-body.get_meta("stone_id")*0.42)
	mount_stone(game.state.stone)
	save()
	ui.notify("물체를 원래 위치로 옮겼습니다")

func recover_knife(index: int):
	for item in loose:
		if is_same(item.knife,game.state.knives[index]):
			item.knife.erase("place")
			remove_body(item.node)
			loose.erase(item)
			save()
			if mode == "menu":
				ui.refresh()
			else:
				ui.walk()
			return

func update_hand():
	if held:
		held.free()
	held = null
	charge = -1
	swing = 0
	var k = game.active()
	if k.is_empty() or k.broken:
		return
	held = group(camera,Vector3(0.29,-0.26,-0.54))
	var knife = blade(held,game.spec(k))
	knife.rotation = Vector3(0.35,0.48,1.38)
	knife.position = Vector3(0.018,0.084,-0.012)
	for part in held.find_children("*","GeometryInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func handle_motion(dt: float):
	if charge >= 0:
		charge = minf(1,charge+dt/CHARGE_TIME)
		ui.show_charge(charge)
	if not held:
		return
	if swing > 0:
		swing = maxf(0,swing-dt)
		var t = 1-swing/SWING_TIME
		var arc = sin(PI*t)
		held.position = Vector3(0.29-0.44*arc,-0.26+0.21*arc,-0.54-0.15*arc)
		held.rotation.z = arc*1.22
		if t>=0.35 and not swing_contact:
			swing_contact = true
			var origin = camera.global_position
			var direction = -camera.global_basis.z
			var target_piece = first_hit(origin,origin+direction*1.95,0.09)
			if target_piece:
				strike(target_piece.piece,target_piece.point,camera.global_basis.x,1.0,game.active())
	else:
		held.position = Vector3(0.29,-0.26+0.004*sin(walk_time),-0.54)
		held.rotation.z = -0.48*maxf(0,charge)

func swing_blade():
	if not held or charge >= 0 or swing > 0:
		return
	swing = SWING_TIME
	swing_contact = false
	play("swing")

func make_knife(k: Dictionary, pos: Vector3) -> Dictionary:
	var length = Edge.LENGTHS[game.spec(k).shape]
	var node = add_body(pos,Vector3(length,0.012,0.052),0.31)
	if game.spec(k).shape not in ["glass","lid"]:
		collider(node,Vector3(-length/2-0.07,0,0),Vector3(0.14,0.027,0.028))
	blade(node,game.spec(k))
	node.set_meta("knife",true)
	node.contact_monitor = true
	node.max_contacts_reported = 6
	var item = {"node":node,"knife":k,"flying":false,"power":0.0,"last":pos,"hit":false}
	loose.append(item)
	return item

func release_knife():
	if not held or charge < 0:
		return
	var amount = charge
	var direction = -camera.global_basis.z
	var item = make_knife(game.active(),camera.global_position+direction*0.48)
	item.node.basis = Basis.looking_at(direction,Vector3.UP)*Basis(Vector3.UP,PI/2)
	item.flying = amount>=DROP_TIME
	item.power = amount
	if item.flying:
		item.node.linear_velocity = direction*(3.5+amount*12.0)
	game.state.active = -1
	update_hand()
	save()
	ui.walk()

func pickup(item: Dictionary):
	if item.flying:
		return
	for i in game.state.knives.size():
		if is_same(game.state.knives[i],item.knife):
			item.knife.erase("place")
			remove_body(item.node)
			loose.erase(item)
			game.state.active = i
			update_hand()
			save()
			ui.walk()
			return

func first_hit(start: Vector3, end: Vector3, radius: float) -> Dictionary:
	var closest = {}
	var distance = INF
	for piece in pieces:
		if piece.get_parent() == carried:
			continue
		var point = piece.hit(start,end,radius)
		if point != null and start.distance_to(point)<distance:
			distance = start.distance_to(point)
			closest = {"piece":piece,"point":point}
	return closest

func strike(piece, point: Vector3, axis: Vector3, force: float, k: Dictionary):
	var cut = game.cut(k,piece.kind,force,piece.fresh)
	if cut.is_empty():
		return
	piece.fresh = false
	game.state.placements.erase("sample"+str(piece.kind))
	var name = DATA.materials[piece.kind].name
	var body = piece.get_parent()
	if cut.ratio >= 0.45:
		var fragments = piece.split(point,axis.normalized(),cut.ratio)
		if not fragments.has(piece):
			pieces.erase(piece)
			remove_body(body)
			for fragment in fragments:
				attach_piece(fragment)
		play("cut")
	else:
		body.apply_central_impulse(-camera.global_basis.z*0.25+Vector3.UP*0.08)
		play("thud")
	save()
	if mode == "walk":
		ui.walk()
	ui.notify("%s   ·   %s   ·   날카로움 −%d" % [name,cut.quality,cut.wear])

func move_object():
	if carried:
		drop_object()
	elif focus_item is RigidBody3D and not focus_item.has_meta("knife"):
		carried = focus_item
		carried.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		carried.freeze = true
		carried.collision_layer = 0
		carried.collision_mask = 0
		carry_basis = camera.global_basis.inverse()*carried.basis
		carry_distance = clampf(camera.position.distance_to(carried.position),0.7,1.4)
		focus_item = null
	ui.walk()

func drop_object(power := 0.0):
	if not carried:
		return
	carried.collision_layer = 2
	carried.collision_mask = 3
	carried.freeze = false
	carried.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	carried.linear_velocity = -camera.basis.z*power
	carried.angular_velocity = Vector3.ZERO
	carried = null
	charge = -1
	save()
	ui.walk()

func hold_object(dt: float):
	if not carried:
		return
	var position = camera.global_position-camera.global_basis.z*carry_distance
	var ray = PhysicsRayQueryParameters3D.create(camera.global_position,position,3)
	var hit = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		position = hit.position+hit.normal*0.25
	var next = carried.position.lerp(position,minf(1,dt*22))
	var query = PhysicsShapeQueryParameters3D.new()
	var shape = carried.get_child(1) if carried.has_meta("piece") else carried.get_child(0)
	query.shape = shape.shape
	query.transform = carried.global_transform
	query.motion = next-carried.position
	query.collision_mask = 3
	query.exclude = [carried.get_rid()]
	var safe = get_world_3d().direct_space_state.cast_motion(query)
	if not safe.is_empty():
		carried.position += query.motion*safe[0]
	carried.basis = camera.global_basis*carry_basis

func physics_objects(dt: float):
	hold_object(dt)
	for body in bodies:
		if body.position.y < -0.4 or body.position.y>4.5 or absf(body.position.x)>6.4 or absf(body.position.z)>10.2:
			reset_body(body)
			body.position = Vector3(0.45,1.35,-2.58)
			ui.notify("물체를 작업대로 회수했습니다")
	for item in loose:
		var node = item.node
		if not item.flying:
			continue
		var direction = node.linear_velocity.normalized()
		if not item.hit:
			var hit = first_hit(item.last,node.position,0.05)
			if hit:
				var axis = direction.cross(Vector3.UP)
				strike(hit.piece,hit.point,axis if axis.length()>0.1 else Vector3.RIGHT,0.55+item.power*0.95,item.knife)
				item.hit = true
		item.last = node.position
		if node.get_contact_count()>0 or node.linear_velocity.length()<0.8:
			item.flying = false
			if item.power >= 1.0:
				node.freeze = true
				node.set_meta("stuck",true)
			play("thud")
			save()
		elif direction.length()>0.1:
			var up = Vector3.RIGHT if absf(direction.y)>0.98 else Vector3.UP
			node.basis = Basis.looking_at(direction,up)*Basis(Vector3.UP,PI/2)
