extends "res://interaction.gd"

var station_id := -1
var resume_work := false
var target := -1
var saved_camera: Transform3D
var action := ""
var progress := 0.0
var result := ""
var detail := ""
var feedback := 0.0
var stopping := false
var closing := false

func _ready():
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(800,450)
	test_mode = OS.get_cmdline_user_args().has("test")
	if not test_mode:
		game.load_game()
	setup()
	add_child(sounds)
	sounds.build()
	add_child(ui)
	ui.setup(self)
	apply_settings()
	spawn()
	populate()
	show_walk()

func spawn():
	camera.position = Vector3(0,1.57,2.15)
	camera.rotation = Vector3(-0.1,0,0)
	camera.fov = 72
	target = -1

func apply_settings():
	sunlight.shadow_enabled = game.state.shadows
	get_viewport().msaa_3d = Viewport.MSAA_2X if game.state.shadows else Viewport.MSAA_DISABLED

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "walk" and not test_mode:
		open_menu(-1)

func close_game():
	closing = true
	if action.is_empty():
		save()
		get_tree().quit()

func show_walk():
	mode = "walk"
	station_id = -1
	if held:
		held.visible = true
	if not test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.walk()
	move_player(0)

func leave():
	if action:
		stopping = true
		ui.banner.text = "현재 동작을 마치고 중단합니다"
		return
	if mode == "work":
		camera.transform = saved_camera
		camera.fov = 72
		if tool:
			tool.free()
	feedback = 0
	stopping = false
	show_walk()

func open_menu(id: int):
	if action or swing > 0:
		return
	resume_work = mode == "work" and id == 8
	if mode == "work":
		leave()
	charge = -1
	if held:
		held.hide()
	station_id = id
	mode = "menu"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.menu(id)

func enter(id: int):
	if id == 0 and held:
		focus()
	elif id == 6:
		fill_samples()
		ui.notify("재료 재고   ·   종이 %d   오이 %d   사과 %d   밧줄 %d" % game.state.materials)
	elif id == 5:
		if not parcel.visible:
			return
		var count = game.state.orders.size()
		game.unpack()
		parcel.hide()
		fill_samples()
		save()
		ui.walk()
		ui.notify("택배 %d개 수령   ·   I  보관함" % count)
		play("cash")
	elif id == 3:
		if arrival > 0:
			open_menu(3)
	else:
		open_menu(id)

func focus():
	if not held or action:
		return
	resume_work = false
	saved_camera = camera.transform
	mode = "work"
	station_id = 0
	held.hide()
	charge = -1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.fov = 42
	var stand = stations[0]
	camera.position = stand.to_global(Vector3(-0.075,1.54,0.51))
	camera.look_at(stand.to_global(Vector3(-0.021,1.1,0)))
	show_tool(game.spec(game.active()),DATA.stones[game.state.stone].color)
	game.state.intro = false
	save()
	result = ""
	detail = ""
	ui.focus()

func interact():
	if swing > 0 or charge >= 0:
		return
	if focus_item and not held:
		for item in loose:
			if item.node == focus_item and not item.flying:
				pickup(item)
				return
	if target >= 0:
		enter(target)

func move_object():
	if swing > 0 or charge >= 0:
		return
	if carried_piece:
		carried_piece.reparent(self)
		carried_piece.position = bounded(camera.position-camera.basis.z*0.95,0.1)
		carried_piece.rotation = Vector3.ZERO
		carried_piece.velocity = Vector3.DOWN
		carried_piece.resting = false
		carried_piece = null
	elif focus_item in pieces:
		carried_piece = focus_item
		carried_piece.reparent(camera)
		carried_piece.position = Vector3(-0.24,-0.22,-0.61)
		carried_piece.rotation = Vector3(0,PI/2,0)
	ui.walk()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if mode == "walk":
			open_menu(-1)
		elif mode == "menu" and (station_id == 7 or resume_work):
			focus()
		else:
			leave()
		get_viewport().set_input_as_handled()
	elif mode == "walk":
		if event is InputEventMouseMotion:
			var sensitivity = 0.0024*game.state.sensitivity
			camera.rotation.y -= event.relative.x * sensitivity
			camera.rotation.x = clampf(camera.rotation.x-event.relative.y*sensitivity,-1.25,1.2)
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_TAB:
					open_menu(8)
				KEY_I:
					open_menu(2)
				KEY_E:
					interact()
				KEY_F:
					move_object()
		elif event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				swing_blade()
			elif event.button_index == MOUSE_BUTTON_RIGHT and held and swing <= 0:
				if event.pressed:
					charge = 0
				else:
					release_knife()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		if mode == "work":
			open_menu(8)
		elif station_id == 8:
			if resume_work:
				focus()
			else:
				leave()
	elif mode == "work" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		request_action()

func _unhandled_input(event):
	if mode == "work" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		request_action()

func _process(dt):
	if mode == "walk":
		move_player(dt)
		walk_visitor(dt)
		handle_motion(dt)
		flight_step(minf(dt,0.05))
	if feedback > 0:
		feedback -= dt
		if feedback <= 0:
			ui.flash.color = Color.TRANSPARENT
	if action:
		animate(dt)

func move_player(dt: float):
	var input = Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	var velocity = input.normalized().rotated(Vector3.UP,camera.rotation.y) * minf(dt,0.06)*3.6
	for axis in [0,2]:
		var next = camera.position
		next[axis] += velocity[axis]
		if walk_allowed(next):
			camera.position[axis] = next[axis]
	walk_time += velocity.length()*3.2
	camera.position.y = 1.57 + 0.021*sin(walk_time) if input.length() else 1.57
	var nearest = -1
	var score = 0.72
	var item = null
	for id in LOCATIONS.size():
		if id == 5 and not parcel.visible or id == 3 and arrival <= 0:
			continue
		var offset = LOCATIONS[id]-camera.position
		var alignment = -camera.basis.z.dot(offset.normalized())
		if offset.length()<3.5 and alignment > score:
			score = alignment
			nearest = id
	for entry in loose:
		var offset = entry.node.position-camera.position
		if not entry.flying and offset.length()<2.6 and -camera.basis.z.dot(offset.normalized())>0.92:
			item = entry.node
			break
	if not item and not carried_piece:
		for piece in pieces:
			var offset = piece.to_global(piece.bounds.get_center())-camera.position
			if offset.length()<2.45 and -camera.basis.z.dot(offset.normalized())>0.95:
				item = piece
				break
	if nearest != target or focus_item != item:
		target = nearest
		focus_item = item
		ui.prompt(target)

func request_action():
	if action or stopping or closing:
		return
	if mode == "work":
		if not game.prediction(game.active()).ready:
			return
		action = "stroke"
		progress = 0
		ui.busy(true)
		play("stroke")

func animate(dt: float):
	var duration = 0.46 if action == "stroke" else 0.39
	if action == "success":
		duration = 0.25
	progress = minf(1,progress+dt/duration)
	if action == "stroke":
		var offset = sin(progress*TAU)
		tool.position = Vector3(0.054*offset,1.106,-0.036*offset)
		tool.rotation.y = 0.11*offset
		tool.rotation.x = 0.38
		stone_wash.scale.z = 1.0 + 0.16*absf(offset)
	elif action == "success":
		tool.rotation.x = 0.38+sin(progress*PI)*0.12
		tool.position.y = 1.106+0.005*sin(progress*PI)
	elif action == "miss":
		tool.rotation.y = 0.38*sin(progress*PI)
		tool.position.y = 1.106+0.051*sin(progress*PI)
		tool.rotation.z = -0.17*sin(progress*PI)
	elif action == "broken":
		var fragment = tool.get_node("Blade")
		fragment.rotation.y = -0.68*progress
		fragment.position.z = -0.053*progress
		fragment.rotation.x = progress*0.25
	if progress < 1:
		return
	var previous = action
	action = ""
	if previous == "stroke":
		resolve_stroke()
	if action:
		progress = 0
		return
	if closing:
		close_game()
	elif stopping:
		leave()
	else:
		ui.busy(false)

func resolve_stroke():
	var k = game.active()
	var old_value = game.payout(k)
	var old_sharp = k.sharp
	var outcome = game.stroke(k)
	action = outcome
	var success = outcome == "success"
	if k.broken:
		update_hand()
	result = {"success":"연마 성공","miss":"삐끗","broken":"칼 파손"}[outcome]
	detail = "날카로움 %+d    ·    %s %+d G" % [k.sharp-old_sharp,"가치" if k.job < 0 else "보수",game.payout(k)-old_value]
	play(outcome)
	save()
	feedback = 0.25
	ui.focus()
	ui.flash.color = Color("7fffc509" if success else "ff66411e")

func reset_game():
	game.reset()
	save()
	apply_settings()
	spawn()
	populate()
	show_walk()
