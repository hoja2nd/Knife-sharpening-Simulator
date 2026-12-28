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
	for i in 45:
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
	assert(app.station_id == 2)
	app.ui.pick(0,false)
	assert(k.strokes == 5)
	key(KEY_SPACE)
	await wait_for_action()
	assert(k.strokes == 6)
	app.leave()
	app.open_menu(3)
	app.ui.accept(0)
	var job = model.active()
	while job.sharp < 44 and not job.broken:
		key(KEY_SPACE)
		await wait_for_action()
	assert(model.reward(job)>=85)
	var cash = model.state.cash
	app.ui.return_job()
	assert(app.mode == "walk")
	assert(model.state.cash >= cash+85 and model.state.completed == 1)
	assert(model.points() >= 1)
	app.open_menu(5)
	app.ui.learn(0)
	assert(0 in model.state.skills)
	app.ui.change_tab(1)
	app.ui.buy("totems",0)
	app.ui.equip(0)
	assert(0 in model.state.equipped)
	app.ui.equip(0)
	assert(model.state.equipped.is_empty())
	app.open_menu(1)
	app.ui.buy("knives",0)
	var sale = model.active()
	assert(model.value(sale) < 90)
	app.open_menu(4)
	cash = model.state.cash
	var price = model.value(sale)
	app.ui.settle(1)
	assert(model.state.cash == cash+price)
	app.open_menu(1)
	app.ui.change_tab(1)
	app.ui.buy("stones",1)
	app.ui.change_stone(1)
	assert(model.state.stone == 1)
	app.open_menu(6)
	app.ui.pick(0,true)
	key(KEY_SPACE)
	await wait_for_action()
	assert(model.state.materials[0] == 0)
	assert(app.ui.cut_button.disabled)
	assert(app.result == "깔끔한 절단" or app.result == "거친 절단")
	app.open_menu(8)
	app.ui.buy("materials",1)
	assert(app.mode == "cut" and app.selected_sample == 1)
	var sharp = k.sharp
	key(KEY_SPACE)
	await wait_for_action()
	assert(model.state.materials[1] == 0 and k.sharp == sharp-1)
	app.open_menu(3)
	app.ui.accept(0)
	assert(model.reward(model.active()) == 0)
	app.open_menu(3)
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
	print("Resume, job completion and failure, shop, resale, skill, totem, stone, cutting and settings passed")
	assert(model.save(FILE))
	var loaded = Model.new()
	assert(loaded.load_game(FILE))
	for key_name in model.state:
		assert(loaded.state[key_name] == model.state[key_name])
	assert(loaded.prediction(loaded.active()) == model.prediction(k))
	loaded.stroke(loaded.active())
	assert(loaded.accept(0))
	loaded.stroke(loaded.active())
	assert(loaded.save(FILE))
	assert(loaded.load_game(FILE))
	assert(loaded.state.knives[0].strokes == k.strokes+1)
	assert(loaded.active().strokes == 1 and loaded.active().job == 0)
	DirAccess.remove_absolute(FILE)
	print("Save and overwrite passed")
	test_risk()
	test_materials()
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

func test_materials():
	var m = Model.new()
	for id in Model.DATA.materials.size():
		var item = Model.DATA.materials[id]
		for offset in [-1,0,15]:
			var k = m.active()
			k.sharp = int(item.need)+offset
			m.state.materials[id] = 1
			var outcome = m.cut(k,id)
			assert(outcome.margin == offset and outcome.wear == item.wear)
			assert(k.sharp == item.need + offset - item.wear)
			assert(m.cut(k,id).is_empty())
	print("All four materials and quality thresholds passed")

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
	m.state.equipped = [0,4]
	m.state.totems = [0,1,4]
	assert(not m.equip(1))
	assert(m.equip(0) and m.equip(1))
	m.state.equipped = [0,4]
	for level in 100:
		k.sharp = level
		assert(m.prediction(k).chance <= 98)
	for i in Model.DATA.knives.size():
		var bought = m.new_knife(i,20)
		assert(m.value(bought) < m.spec(bought).price)
	print("Loss, streak, breakage, sharpness cap and stacked probability passed")
