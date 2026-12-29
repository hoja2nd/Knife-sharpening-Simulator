extends "res://workshop.gd"

const Cuttable = preload("res://cuttable.gd")
const SAMPLE_POINTS = [
	Vector3(-1.05,1.011,-2.44),Vector3(-4.78,1.575,1.65),
	Vector3(0.58,1.056,4.48),Vector3(4.31,0.049,-7.82)
]
const CHARGE_TIME = 1.0
const DROP_TIME = 0.18
const SWING_TIME = 0.36
var held: Node3D
var loose := []
var pieces := []
var carried_piece: MeshInstance3D
var focus_item: Node3D
var charge := -1.0
var swing := 0.0
var swing_contact := false
var arrival := 0.0
var departing := false
var game = preload("res://economy.gd").new()
var ui = preload("res://screen.gd").new()

var mode := "walk"
var test_mode := false
var walk_time := 0.0
var sounds = preload("res://effects.gd").new()

func save():
	if not test_mode and not game.save():
		ui.notify("저장 실패 · 저장 공간을 확인하세요")

func play(id: String):
	if not test_mode:
		sounds.sound(id,game.state.volume)

func populate():
	for item in loose:
		item.node.free()
	loose.clear()
	for piece in pieces:
		piece.free()
	pieces.clear()
	carried_piece = null
	focus_item = null
	for k in game.state.knives:
		if k.has("place"):
			var data = k.place
			var node = blade(self,game.spec(k))
			node.position = Vector3(data[0],data[1],data[2])
			node.rotation = Vector3(data[3],data[4],data[5])
			loose.append({"node":node,"knife":k,"velocity":Vector3.ZERO,"stuck":data[6],"flying":false})
	parcel.visible = not game.state.orders.is_empty()
	fill_samples()
	prepare_visitor()
	update_hand()

func fill_samples():
	for id in DATA.materials.size():
		if game.state.materials[id] == 0 or pieces.any(func(p): return p.kind == id and p.fresh):
			continue
		var piece = Cuttable.new()
		add_child(piece)
		piece.build(id)
		piece.position = SAMPLE_POINTS[id]
		if id == 2:
			piece.rotation.x = PI/2
		if id == 3:
			piece.rotation.y = PI/2
		pieces.append(piece)

func prepare_visitor():
	departing = false
	arrival = 0.0
	customer.position = GATE
	customer.rotation.y = 0
	build_customer(game.state.visit)
	client_item.visible = game.job_index() < 0

func send_visitor():
	departing = true
	client_item.visible = false
	customer.rotation.y = PI

func walk_visitor(dt: float):
	var dest = GATE if departing else LOCATIONS[3]*Vector3(1,0,1)
	var speed = 1.95
	if customer.position.distance_to(dest)>0.02:
		customer.position = customer.position.move_toward(dest,dt*speed)
		if not animation.is_playing():
			animation.play("walk")
		arrival = 0.0
	elif departing:
		prepare_visitor()
	else:
		arrival += dt
		if animation.is_playing():
			animation.seek(0.06,true)
			animation.pause()
		customer.rotation.y = lerp_angle(customer.rotation.y,0.0,dt*4)
	var open = absf(camera.position.z+5)<1.8 and absf(camera.position.x-3.85)<1.6
	open = open or absf(customer.position.z+5)<1.8
	door.rotation.y = move_toward(door.rotation.y,1.52 if open else 0,dt*3.5)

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
	if not held:
		return
	if charge >= 0:
		charge = minf(1,charge+dt/CHARGE_TIME)
		ui.show_charge(charge)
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
			var target_piece = first_hit(origin,origin+direction*1.95,0.12)
			if target_piece:
				strike(target_piece.piece,target_piece.point,camera.global_basis.x,1.0)
	else:
		held.position = Vector3(0.29,-0.26+0.004*sin(walk_time),-0.54)
		held.rotation.z = -0.48*maxf(0,charge)

func swing_blade():
	if not held or charge >= 0 or swing > 0:
		return
	swing = SWING_TIME
	swing_contact = false
	play("swing")

func release_knife():
	if not held or charge < 0:
		return
	var amount = charge
	var throwing = amount >= DROP_TIME
	var k = game.active()
	var direction = -camera.global_basis.z
	var node = blade(self,game.spec(k))
	node.position = bounded(camera.position+direction*0.46,0.1)
	node.basis = flight_basis(direction)
	var motion = direction*(3.5+amount*12.0) if throwing else Vector3.DOWN*0.1
	var item = {"node":node,"knife":k,"velocity":motion,"flying":throwing,"stuck":false,"charge":amount,"hit":false}
	loose.append(item)
	record_place(item)
	game.state.active = -1
	update_hand()
	save()
	ui.walk()

func flight_basis(direction: Vector3) -> Basis:
	var up = Vector3.RIGHT if absf(direction.y) > 0.98 else Vector3.UP
	return Basis.looking_at(direction,up)*Basis(Vector3.UP,PI/2)

func record_place(item: Dictionary):
	var p = item.node.position
	var r = item.node.rotation
	item.knife.place = [p.x,p.y,p.z,r.x,r.y,r.z,item.stuck]

func pickup(item: Dictionary):
	var index = game.state.knives.find(item.knife)
	if index < 0 or item.flying:
		return
	focus_item = null
	item.knife.erase("place")
	item.node.free()
	loose.erase(item)
	game.state.active = index
	update_hand()
	save()
	ui.walk()

func first_hit(start: Vector3, end: Vector3, radius: float) -> Dictionary:
	var closest = {}
	var distance = INF
	for piece in pieces:
		if piece == carried_piece:
			continue
		if (start.z+5)*(piece.position.z+5)<0 and absf(piece.position.x-3.85)>1.0:
			continue
		var point = piece.hit(start,end,radius)
		if point != null and start.distance_to(point)<distance:
			distance = start.distance_to(point)
			closest = {"piece":piece,"point":point}
	return closest

func strike(piece, point: Vector3, axis: Vector3, force: float, k := game.active()) -> bool:
	var cut = game.cut(k,piece.kind,force,piece.fresh)
	if cut.is_empty():
		return false
	piece.fresh = false
	var name = DATA.materials[piece.kind].name
	if cut.ratio >= 0.45:
		var normal = axis.normalized()
		var fragments = piece.split(point,normal,cut.ratio)
		if not fragments.has(piece):
			if focus_item == piece:
				focus_item = null
			pieces.erase(piece)
			pieces.append_array(fragments)
		play("cut")
	else:
		piece.velocity = -camera.global_basis.z*0.56+Vector3.UP*0.3
		piece.resting = false
		play("thud")
	save()
	if mode == "walk":
		ui.walk()
	ui.notify("%s   ·   %s   ·   날카로움 −%d" % [name,cut.quality,cut.wear])
	return cut.ratio >= 1.0

func surface_height(pos: Vector3) -> float:
	var height = 0.025 if pos.z < -5 else 0.0
	for id in [0,1,2,4,6]:
		var local = stations[id].to_local(pos)
		if absf(local.x)<(1.55 if id == 0 else 1.27) and absf(local.z)<0.54:
			height = 1.0
			if id == 2 and absf(local.x)<1.12 and absf(local.z)<0.43:
				height = 1.54
			if id == 0 and absf(local.x)<0.17 and absf(local.z)<0.09:
				height = 1.1
	return height

func bounded(pos: Vector3, margin: float) -> Vector3:
	var outside = pos.z < -5
	pos.x = clampf(pos.x,1.2+margin if outside else -5.9+margin,5.9-margin)
	pos.z = clampf(pos.z,-9.5+margin,4.9-margin)
	if absf(pos.z+5)<margin and absf(pos.x-3.85)>1.03-margin:
		pos.z = -5-margin if outside else -5+margin
	pos.y = minf(pos.y,3.89)
	return pos

func walk_allowed(pos: Vector3) -> bool:
	if not bounded(pos,0.29).is_equal_approx(pos):
		return false
	for id in [0,1,2,4,6]:
		var local = stations[id].to_local(pos)
		if absf(local.x)<(1.84 if id == 0 else 1.55) and absf(local.z)<0.84:
			return false
	return true

func flight_step(dt: float):
	for item in loose:
		if item.stuck or item.velocity.is_zero_approx() and not item.flying:
			continue
		var node = item.node
		var start = node.position
		item.velocity.y -= 9.8*dt
		var next = start+item.velocity*dt
		if item.flying:
			node.basis = flight_basis(item.velocity.normalized())
		if item.flying and not item.hit:
			var hit = first_hit(start,next,0.045)
			if hit:
				var direction = item.velocity.normalized()
				var axis = direction.cross(Vector3.UP)
				if axis.length()<0.1:
					axis = Vector3.RIGHT
				item.hit = true
				var sliced = strike(hit.piece,hit.point,axis,0.55+item.charge*0.95,item.knife)
				if item.charge < 1.0:
					item.flying = false
					item.velocity *= 0.17
				elif not sliced:
					item.stuck = true
					item.flying = false
					node.position = hit.point-direction*0.055
					hit.piece.velocity = Vector3.ZERO
					hit.piece.resting = true
					record_place(item)
					save()
					continue
		var inside = bounded(next,0.1)
		if (start.z+5)*(next.z+5)<0 and absf(next.x-3.85)>0.92:
			inside.z = -5+signf(start.z+5)*0.1
		var floor_y = surface_height(inside)+0.025
		var landed = inside.y <= floor_y
		if landed or not inside.is_equal_approx(next):
			if item.flying and item.charge >= 1.0:
				item.stuck = true
				inside.y = maxf(floor_y+0.08,inside.y)
				if landed:
					node.rotation = Vector3(0,0,-PI/2)
				play("thud")
			elif landed:
				inside.y = floor_y
				node.rotation = Vector3(0,node.rotation.y,0)
				play("thud")
			else:
				item.velocity = Vector3(0,-0.1,0)
				item.flying = false
				node.position = inside
				continue
			item.velocity = Vector3.ZERO
			item.flying = false
			node.position = inside
			record_place(item)
			save()
		else:
			node.position = inside
	for piece in pieces:
		if piece.resting or piece == carried_piece:
			continue
		piece.velocity.y -= 9.8*dt
		var pos = bounded(piece.position+piece.velocity*dt,0.07)
		var height = surface_height(pos)-piece.basis.y.dot(piece.bounds.get_center())+0.04
		if pos.y <= height:
			pos.y = height
			piece.velocity = Vector3.ZERO
			piece.resting = true
		piece.position = pos
