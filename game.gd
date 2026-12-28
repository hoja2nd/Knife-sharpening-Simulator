extends "res://workshop.gd"

const Economy = preload("res://economy.gd")
const Screen = preload("res://screen.gd")
const Effects = preload("res://effects.gd")
var game = Economy.new()
var ui = Screen.new()
var sounds = Effects.new()
var mode := "walk"
var station_id := -1
var target := -1
var saved_camera: Transform3D
var selected_sample := 0
var cut_height := 0.0
var queue := 0
var action := ""
var progress := 0.0
var result := ""
var detail := ""
var feedback := 0.0
var stopping := false
var closing := false
var walk_time := 0.0
var test_mode := false

func _ready():
	get_tree().auto_accept_quit = false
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
	show_walk()

func spawn():
	camera.position = Vector3(0,1.57,2.15)
	camera.rotation = Vector3(-0.1,0,0)
	camera.fov = 72
	target = -1

func apply_settings():
	sunlight.shadow_enabled = game.state.shadows
	get_viewport().msaa_3d = Viewport.MSAA_2X if game.state.shadows else Viewport.MSAA_DISABLED

func save():
	if not test_mode and not game.save():
		ui.notify("저장 실패 · 저장 공간을 확인하세요")

func play(id: String):
	if not test_mode:
		sounds.sound(id,game.state.volume)

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "walk":
		open_menu(-1)

func close_game():
	closing = true
	if action.is_empty():
		save()
		get_tree().quit()

func show_walk():
	mode = "walk"
	station_id = -1
	if not test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.walk()
	move_player(0)

func leave():
	if action:
		stopping = true
		queue = mini(queue,1)
		ui.pending(queue)
		return
	if mode == "work" or mode == "cut":
		camera.transform = saved_camera
		camera.fov = 72
		if tool:
			tool.free()
		if test_item:
			test_item.free()
	feedback = 0
	stopping = false
	show_walk()

func open_menu(id: int):
	if action:
		return
	if mode == "work" or mode == "cut":
		leave()
	station_id = id
	mode = "menu"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.menu(id)

func enter(id: int):
	if id == 0 and not game.active().is_empty() and not game.active().broken:
		focus(false)
	elif id == 6 and personal():
		focus(true)
	else:
		open_menu(id)

func personal() -> bool:
	return not game.active().is_empty() and game.active().job < 0 and not game.active().broken

func focus(cutting: bool):
	if mode == "work" or mode == "cut":
		leave()
	saved_camera = camera.transform
	mode = "cut" if cutting else "work"
	station_id = 6 if cutting else 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.fov = 49
	var stand = stations[station_id]
	camera.position = stand.to_global(Vector3(0,1.91,1.08))
	camera.look_at(stand.to_global(Vector3(0,1.17,0)))
	show_tool(game.spec(game.active()),DATA.stones[game.state.stone].color,cutting,false)
	if cutting:
		sample(selected_sample)
	else:
		game.state.intro = false
		save()
	result = ""
	detail = ""
	ui.focus()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if mode == "walk":
			open_menu(-1)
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
					open_menu(2)
				KEY_E:
					if target >= 0:
						enter(target)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and target >= 0:
			enter(target)
	elif mode in ["work","cut"] and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		request_action()

func _unhandled_input(event):
	if mode in ["work","cut"] and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		request_action()

func _process(dt):
	if mode == "walk":
		move_player(dt)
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
		var allowed = absf(next.x)<5.55 and absf(next.z)<4.55
		for id in stations.size():
			var local = stations[id].to_local(next)
			if absf(local.x)<(1.87 if id == 0 else 1.59) and absf(local.z)<0.9:
				allowed = false
		if allowed:
			camera.position[axis] = next[axis]
	walk_time += velocity.length()*3.2
	camera.position.y = 1.57 + 0.021*sin(walk_time) if input.length() else 1.57
	var nearest = -1
	var score = 0.67
	for id in LOCATIONS.size():
		var offset = LOCATIONS[id]-camera.position
		var alignment = -camera.basis.z.dot(offset.normalized())
		if offset.length()<3.55 and alignment > score:
			score = alignment
			nearest = id
	if nearest != target:
		target = nearest
		ui.prompt(target)

func request_action():
	if stopping or closing:
		return
	if mode == "work":
		if not game.prediction(game.active()).ready:
			return
		queue += 1
		if action.is_empty():
			begin_stroke()
		ui.pending(queue)
	elif mode == "cut" and action.is_empty() and game.state.materials[selected_sample] > 0:
		sample(selected_sample)
		tool.position = Vector3(0,1.39,0.11)
		tool.rotation = Vector3(0.95,0,-0.12)
		cut_height = 1.09
		if game.active().sharp < DATA.materials[selected_sample].need:
			cut_height += [0.005,0.1,0.2,0.1][selected_sample]
		action = "cut"
		progress = 0
		ui.busy(true)

func begin_stroke():
	action = "stroke"
	progress = 0
	ui.busy(true)
	play("stroke")

func animate(dt: float):
	var duration = 0.46 if action == "stroke" else 0.39
	progress = minf(1,progress+dt/duration)
	if action == "stroke":
		var offset = sin(progress*TAU)
		tool.position = Vector3(0.1*offset,1.168,-0.09*offset)
		tool.rotation.y = 0.04*offset
		tool.rotation.x = 0.35
	elif action == "cut":
		tool.position = Vector3(0.06*progress,lerpf(1.39,cut_height,progress),0.11*(1-progress)-0.025)
		tool.rotation.z = -0.12*(1-progress)
	elif action == "miss":
		tool.rotation.y = 0.38*sin(progress*PI)
		tool.position.y = 1.165+0.09*sin(progress*PI)
	elif action == "broken":
		var fragment = tool.get_node("Blade")
		fragment.rotation.y = -0.68*progress
		fragment.position.z = -0.085*progress
	elif action == "split":
		for i in 2:
			var half = test_item.get_child(i)
			half.position.z += (1 if i else -1)*dt*(0.38 if result == "깔끔한 절단" else 0.13)
			if result == "거친 절단":
				half.rotation.x = (1 if i else -1)*progress*0.35
	elif action == "bounce":
		tool.position.y = lerpf(cut_height,1.39,progress)
		test_item.rotation.y = sin(progress*PI)*0.15
	if progress < 1:
		return
	var previous = action
	action = ""
	if previous == "stroke":
		resolve_stroke()
	elif previous == "cut":
		resolve_cut()
	if action:
		progress = 0
		return
	if closing:
		close_game()
	elif stopping:
		queue = 0
		leave()
	elif queue > 0:
		begin_stroke()
	else:
		ui.busy(false)

func resolve_stroke():
	var k = game.active()
	var old_value = game.payout(k)
	var old_sharp = k.sharp
	var outcome = game.stroke(k)
	queue -= 1
	var success = outcome == "success"
	if not success:
		action = outcome
	result = {"success":"연마 성공","miss":"삐끗","broken":"칼 파손"}[outcome]
	detail = "날카로움 %+d    ·    %s %+d G" % [k.sharp-old_sharp,"가치" if k.job < 0 else "보수",game.payout(k)-old_value]
	if not game.prediction(k).ready:
		queue = 0
	play(outcome)
	save()
	feedback = 0.25
	ui.focus()
	ui.flash.color = Color("7fffc518" if success else "ff664134")
	ui.pending(queue)

func resolve_cut():
	var cut = game.cut(game.active(),selected_sample)
	result = cut.quality
	detail = "%s −1    ·    날카로움 −%d" % [DATA.materials[selected_sample].name,cut.wear]
	action = "split" if cut.margin >= 0 else "bounce"
	play("cut" if cut.margin >= 0 else "thud")
	save()
	ui.focus()

func reset_game():
	game.reset()
	save()
	apply_settings()
	spawn()
	show_walk()

