extends SceneTree

const Model = preload("res://economy.gd")
const FILE = "user://test-workshop.json"
var app
var model
var cycles := 0
var previous := 0.0
var running := false

func _initialize():
	run.call_deferred()

func key(code: Key):
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func click(pos: Vector2):
	var event = InputEventMouseButton.new()
	event.position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func wait_for_action():
	while app.action:
		await process_frame

func burst():
	for i in 10:
		click(root.get_visible_rect().size*0.5)
		key(KEY_SPACE)

func check_stroke(outcome: String, stop := false):
	var k = model.active()
	var start = k.strokes
	var start_cycles = cycles
	click(root.get_visible_rect().size*0.5)
	assert(app.action == "stroke" and app.ui.work_button.disabled)
	assert(app.ui.work_button.text == "연마 중")
	await process_frame
	burst()
	assert(app.action == "stroke" and k.strokes == start)
	if stop:
		key(KEY_ESCAPE)
		assert(app.stopping and app.mode == "work")
	while app.action == "stroke":
		await process_frame
	assert(app.action == outcome and k.strokes == start+1)
	assert(app.ui.work_button.disabled)
	burst()
	await wait_for_action()
	for i in 20:
		await process_frame
	assert(cycles == start_cycles+1 and k.strokes == start+1 and app.action.is_empty())
	assert(app.mode == ("walk" if stop else "work"))
	if not stop:
		assert(app.ui.work_button.disabled == k.broken)

func set_outcome(outcome: String):
	var trial = Model.new()
	trial.state = model.state.duplicate(true)
	for seed_value in 1000:
		trial.rng.seed = seed_value
		if trial.stroke(model.active().duplicate()) == outcome:
			model.rng.seed = seed_value
			return
	assert(false, "No seed for "+outcome)

func _process(_dt: float) -> bool:
	if app and app.action == "stroke":
		if not running or app.progress < previous:
			cycles += 1
		running = true
		previous = app.progress
	else:
		running = false
	return false

func run():
	assert(OS.get_cmdline_user_args().has("test"))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	model = app.game
	model.rng.seed = 835
	await process_frame
	assert(app.mode == "walk")
	var move = InputEventKey.new()
	move.keycode = KEY_W
	move.physical_keycode = KEY_W
	move.pressed = true
	Input.parse_input_event(move)
	for i in 30:
		await process_frame
	move.pressed = false
	Input.parse_input_event(move)
	assert(app.target == 0)
	key(KEY_E)
	await process_frame
	assert(app.mode == "work")
	key(KEY_TAB)
	assert(app.station_id == 8 and app.resume_work)
	key(KEY_TAB)
	assert(app.mode == "work" and app.held)
	await process_frame
	var k = model.active()
	var before = model.value(k)
	click(Vector2(85,85))
	assert(app.action.is_empty())
	await check_stroke("success")
	await check_stroke("success")
	assert(cycles == 2 and k.strokes == 2)
	for i in 3:
		key(KEY_SPACE)
		await wait_for_action()
	assert(not app.sounds.playing)
	assert(model.value(k) > before and k.sharp <= 100)
	print("Success: 10 clicks + 10 Space presses per phase ignored, next click accepted")
	key(KEY_ESCAPE)
	assert(app.mode == "walk")
	key(KEY_TAB)
	assert(app.station_id == 8)
	key(KEY_TAB)
	key(KEY_I)
	assert(app.station_id == 2)
	app.ui.select_knife(0)
	assert(k.strokes == 5 and app.held)
	app.enter(0)
	key(KEY_SPACE)
	await wait_for_action()
	assert(k.strokes == 6)
	app.leave()
	app.walk_visitor(3.5)
	while app.arrival <= 0:
		await process_frame
	assert(app.customer.position.z > -5)
	app.enter(3)
	app.ui.accept(0)
	assert(app.held and app.mode == "walk")
	var job = model.active()
	app.enter(0)
	while job.sharp < 44 and not job.broken:
		key(KEY_SPACE)
		await wait_for_action()
	assert(model.reward(job)>=85)
	var cash = model.state.cash
	app.leave()
	app.enter(3)
	app.ui.settle(1)
	assert(app.mode == "walk" and app.departing)
	assert(model.state.cash >= cash+85 and model.state.completed == 1)
	assert(model.points() >= 1)
	key(KEY_TAB)
	app.ui.learn(0)
	assert(0 in model.state.skills)
	app.open_menu(1)
	app.ui.buy("knives",0)
	assert(not model.buy("knives",10) and not model.buy("knives",9))
	assert(app.parcel.visible and model.state.knives.size() == 1)
	app.ui.change_tab(1)
	app.ui.buy("stones",1)
	assert(not model.buy("stones",1))
	app.ui.change_tab(2)
	app.ui.buy("materials",1)
	assert(model.state.orders.size()==3 and model.state.materials[1]==2)
	assert(model.save(FILE))
	var order_save = Model.new()
	assert(order_save.load_game(FILE) and order_save.state.orders.size() == 3)
	app.leave()
	app.enter(5)
	assert(model.state.materials[1]==3 and model.state.orders.is_empty() and not app.parcel.visible)
	app.open_menu(4)
	cash = model.state.cash
	var price = model.value(model.state.knives[1])
	app.ui.settle(1)
	assert(model.state.cash == cash+price)
	app.open_menu(1)
	app.ui.change_tab(1)
	app.ui.change_stone(1)
	assert(model.state.stone == 1)
	app.leave()
	app.walk_visitor(3.5)
	while app.departing or app.arrival <= 0:
		await process_frame
	app.enter(3)
	app.ui.accept(6)
	assert(model.spec(model.active()).shape == "scrap")
	assert(model.reward(model.active()) == 0)
	app.enter(3)
	cash = model.state.cash
	app.ui.settle(1)
	assert(model.state.cash == cash and model.state.completed == 1)
	app.open_menu(-1)
	app.ui.toggle_quality()
	app.ui.adjust(0.2,"volume")
	app.ui.confirm(true)
	app.ui.confirm(false)
	assert(model.state.cash == cash)
	assert(not app.sounds.playing)
	print("Visitor, job, delivery, resale, skill, stone and settings passed")
	assert(model.save(FILE))
	var loaded = Model.new()
	assert(loaded.load_game(FILE))
	for key_name in model.state:
		assert(loaded.state[key_name] == model.state[key_name])
	assert(loaded.prediction(loaded.state.knives[0]) == model.prediction(k))
	loaded.state.active = 0
	loaded.stroke(loaded.active())
	assert(loaded.accept(loaded.visitor_job()))
	loaded.stroke(loaded.active())
	assert(loaded.save(FILE))
	assert(loaded.load_game(FILE))
	assert(loaded.state.knives[0].strokes == k.strokes+1)
	assert(loaded.active().strokes == 1 and loaded.active().job == 7)
	DirAccess.remove_absolute(FILE)
	print("Save and overwrite passed")
	test_migration()
	test_risk()
	test_materials()
	await test_movement()
	app.reset_game()
	assert(model.state.cash == 240 and model.state.xp == 0)
	app.enter(0)
	set_outcome("success")
	await check_stroke("success",true)
	print("Interrupt: exactly one finished stroke before leaving")
	app.enter(0)
	model.active().sharp = 88
	set_outcome("miss")
	await check_stroke("miss")
	model.active().failures = 4
	set_outcome("broken")
	await check_stroke("broken")
	burst()
	assert(app.action.is_empty() and model.active().strokes == 3)
	print("Miss and breakage: extra input ignored during animation, no delayed strokes")
	quit()

func test_migration():
	var old = Model.new()
	old.state.erase("orders")
	old.state.erase("visit")
	old.state.totems = [0,2]
	old.state.equipped = [0]
	old.state.materials = [0,0,0,0]
	assert(old.save(FILE))
	var restored = Model.new()
	assert(restored.load_game(FILE))
	assert(restored.state.cash == old.state.cash+340)
	assert(not restored.state.has("totems") and not restored.state.has("equipped"))
	assert(restored.state.knives == old.state.knives)
	assert(restored.save(FILE))
	assert(restored.load_game(FILE))
	assert(restored.state.cash == old.state.cash+340)
	DirAccess.remove_absolute(FILE)
	print("Legacy save and one-time refund passed")

func test_materials():
	var m = Model.new()
	for id in Model.DATA.materials.size():
		var item = Model.DATA.materials[id]
		var k = m.active()
		k.sharp = 0
		assert(m.cut(k,id,1.0,true).quality == "미절단")
		k.sharp = int(item.need*0.7)
		assert(m.cut(k,id,1.0,true).quality == "얕은 절단")
		k.sharp = int(item.need)
		assert(m.cut(k,id,1.0,false).quality == "절단")
		assert(m.cut(k,id,1.0,true).is_empty())
		k.sharp = int(item.need*1.4)
		assert(m.cut(k,id,1.0,false).quality == "깔끔한 절단")
	print("Four materials and cutting power passed")

func right(pressed: bool):
	var event = InputEventMouseButton.new()
	event.pressed = pressed
	event.button_index = MOUSE_BUTTON_RIGHT
	root.push_input(event)

func test_movement():
	app.reset_game()
	app.camera.position = Vector3(3.85,1.57,-3.3)
	var move = InputEventKey.new()
	move.physical_keycode = KEY_W
	move.keycode = KEY_W
	move.pressed = true
	Input.parse_input_event(move)
	for i in 120:
		await process_frame
	move.pressed = false
	Input.parse_input_event(move)
	assert(app.camera.position.z < -8.5 and app.camera.position.z > -9.5)
	assert(not app.walk_allowed(Vector3(1.2,1.57,-6.0)))
	app.camera.position = Vector3(0,1.57,1.5)
	right(true)
	right(false)
	for i in 45:
		await process_frame
	assert(model.active().is_empty() and app.loose.size()==1)
	var dropped = app.loose[0].node
	assert(dropped.position.y<0.05)
	app.camera.look_at(dropped.position)
	await process_frame
	key(KEY_E)
	assert(app.held and app.loose.is_empty())
	app.camera.rotation = Vector3.ZERO
	right(true)
	for i in 65:
		await process_frame
	assert(app.charge == 1 and app.ui.charge_meter.value == 1)
	right(false)
	for i in 45:
		await process_frame
	assert(app.loose[0].stuck)
	assert(model.active().is_empty() and model.state.knives[0].has("place"))
	app.pickup(app.loose[0])
	assert(app.held)
	print("Yard, drop, retrieval, charged throw and sticking passed")
	app.camera.position = Vector3(-1.05,1.57,-1.1)
	app.camera.look_at(app.pieces[0].position)
	model.active().sharp = 90
	click(root.get_visible_rect().size*0.5)
	for i in 30:
		await process_frame
	assert(model.state.materials[0] == 1 and app.pieces.size()==5)
	var total = 0.0
	for piece in app.pieces:
		if piece.kind == 0:
			total += piece.volume
	assert(total > 0.0008)
	print("Swing split, consumption and physical fragments passed")
	app.reset_game()
	app.camera.position = Vector3(-1.05,1.57,-1.1)
	app.camera.look_at(app.pieces[0].position)
	model.active().sharp = 90
	right(true)
	for i in 62:
		await process_frame
	right(false)
	for i in 20:
		await process_frame
	assert(app.loose[0].stuck and app.pieces.size()==5)
	assert(model.state.materials[0] == 1)
	assert(model.save(FILE))
	var restored = Model.new()
	assert(restored.load_game(FILE))
	assert(restored.state.knives[0].place[6] and restored.active().is_empty())
	DirAccess.remove_absolute(FILE)
	var fragment = app.pieces.back()
	var count = 0
	while fragment and count < 10:
		var result = fragment.split(fragment.to_global(fragment.bounds.get_center()),Vector3.RIGHT,2)
		app.pieces.erase(fragment)
		app.pieces.append_array(result)
		fragment = result.front() if not result.is_empty() else null
		count += 1
	assert(fragment == null)
	print("Throw slicing, stuck knife save and small piece removal passed")

func test_risk():
	var m = Model.new()
	var k = m.active()
	k.sharp = 88
	var p = m.prediction(k)
	var missed = false
	for i in 100:
		var test = k.duplicate()
		var result = m.stroke(test)
		if result == "miss":
			missed = true
			assert(m.value(test)<m.value(k) and test.failures == 1)
			assert(m.prediction(test).risk > p.risk)
			break
	assert(missed)
	k.failures = 4
	m.state.stone = 4
	var broken = false
	for i in 100:
		var test = k.duplicate()
		if m.stroke(test) == "broken":
			assert(m.value(test) == 0 and m.stroke(test) == "")
			broken = true
			break
	assert(broken)
	k.sharp = 99
	k.failures = 0
	for i in 100:
		var test = k.duplicate()
		if m.stroke(test) == "success":
			assert(test.sharp == 100 and test.failures == 0 and m.stroke(test) == "")
			break
	m.state.skills = [0,1,2,3,4,5,6,7]
	for level in 100:
		k.sharp = level
		assert(m.prediction(k).chance <= 98)
	for i in Model.DATA.knives.size():
		if Model.DATA.knives[i].get("job_only",false):
			continue
		var bought = m.new_knife(i,20)
		assert(m.value(bought) < m.spec(bought).price)
	print("Loss, streak, breakage, sharpness cap and stacked probability passed")
