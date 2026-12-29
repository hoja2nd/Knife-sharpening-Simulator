extends SceneTree

const Model = preload("res://economy.gd")
const Edge = preload("res://edge.gd")
const FILE = "user://test-workshop.json"
var app
var game

func _initialize():
	run.call_deferred()

func key(code: Key, pressed := true):
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event)

func button(id: MouseButton, pressed: bool):
	var event = InputEventMouseButton.new()
	event.button_index = id
	event.pressed = pressed
	root.push_input(event)

func move(delta: Vector2):
	var event = InputEventMouseMotion.new()
	event.relative = delta
	event.screen_relative = delta
	root.push_input(event)

func frames(count: int):
	for i in count:
		await physics_frame

func walk(code: Key, count: int):
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await frames(count)
	event.pressed = false
	Input.parse_input_event(event)
	await frames(2)

func test_quality():
	var m = Model.new()
	var k = m.active()
	var uniform = Edge.initial(60)
	var biased = Edge.initial(60)
	biased[0].fill(85)
	biased[1].fill(35)
	var uneven = Edge.initial(60)
	uneven[0][0] = 20
	uneven[0][1] = 100
	assert(Edge.evaluate(uniform).quality>Edge.evaluate(uneven).quality)
	assert(Edge.evaluate(uniform).quality>Edge.evaluate(biased).quality)
	k.zones = biased
	assert(m.assessment(k,0).penalty == 0 and m.assessment(k,5).penalty>0)
	assert(m.assessment(k,5).score<m.assessment(k,0).score)
	var before = m.stability(k)
	m.state.xp = 200
	assert(m.learn(0))
	assert(m.stability(k)<before)
	var wobble = Edge.deviation(0.23,before)
	assert(Edge.deviation(0.23,m.stability(k)).length()<wobble.length())
	var stone = Model.DATA.stones[0]
	var start = k.zones[0][0]
	m.grind(k,stone,0,[1,0,0,0,0,0,0,0],0.1,48)
	assert(k.zones[0][0]<start and k.zones[0][1]==85 and k.zones[1][0]==35)
	print("Quality: same mean, unequal regions and sides; customer sensitivity, skill damping, angle damage passed")

func test_save():
	var old = Model.new()
	old.state.erase("version")
	old.state.erase("placements")
	old.state.knives[0].erase("zones")
	old.state.knives[0].erase("best")
	old.state.knives[0].erase("earned")
	old.state.knives[0].sharp = 62
	old.state.knives[0].strokes = 7
	old.state.cash = 750
	old.state.xp = 91
	old.state.skills = [0,2]
	old.state.orders = [{"group":"stones","id":1}]
	assert(old.save(FILE))
	var loaded = Model.new()
	assert(loaded.load_game(FILE))
	assert(loaded.active().zones == Edge.initial(62))
	assert(loaded.state.cash == 750 and loaded.state.xp == 91 and loaded.state.orders.size()==1)
	assert(FileAccess.file_exists(FILE+".v1.bak"))
	loaded.active().zones[0][0] = 73.4
	assert(loaded.save(FILE))
	assert(loaded.load_game(FILE))
	assert(is_equal_approx(loaded.active().zones[0][0],73.4))
	DirAccess.remove_absolute(FILE)
	DirAccess.remove_absolute(FILE+".v1.bak")
	print("Legacy backup, zone migration, progress and orders passed")

func run():
	assert(OS.get_cmdline_user_args().has("test"))
	test_quality()
	test_save()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	game = app.game
	await frames(5)
	assert(app.held and app.target==0)
	key(KEY_E)
	assert(app.mode=="work")
	var k = game.active()
	var original = k.zones.duplicate(true)
	move(Vector2(235,0))
	assert(k.zones==original)
	button(MOUSE_BUTTON_LEFT,true)
	move(Vector2(0,-20))
	assert(app.coverage[0]>0 and app.coverage[7]==0)
	assert(k.zones[0][0]>20 and k.zones[0][7]==20 and k.zones[1]==original[1])
	var partial = k.zones.duplicate(true)
	move(Vector2(0,250))
	assert(app.coverage.max()==0)
	var outside = k.zones.duplicate(true)
	move(Vector2(16,0))
	assert(k.zones==outside)
	partial = outside
	await frames(10)
	assert(k.zones == partial)
	button(MOUSE_BUTTON_LEFT,false)
	key(KEY_F)
	key(KEY_R)
	button(MOUSE_BUTTON_LEFT,true)
	move(Vector2(0,-55))
	assert(k.zones[1][0]>20 and k.zones[0]==partial[0])
	button(MOUSE_BUTTON_LEFT,false)
	key(KEY_Q)
	assert(app.ui.inspect_panel.visible)
	key(KEY_TAB)
	assert(app.station_id==8)
	key(KEY_TAB)
	assert(app.mode=="work")
	key(KEY_ESCAPE)
	assert(app.mode=="walk")
	print("Direct input: off-stone, stationary, partial coverage, flip, inspection and resume passed")
	await walk(KEY_S,55)
	assert(app.player.position.z>1)
	await walk(KEY_W,55)
	assert(app.player.position.z<0)
	app.player.position = Vector3(3.85,0.03,-3.1)
	await frames(2)
	await walk(KEY_W,68)
	assert(app.player.position.z < -6.2)
	await walk(KEY_S,68)
	assert(app.player.position.z > -4.1)
	app.player.position = Vector3(0,0.03,-0.36)
	await frames(2)
	print("Continuous house, workshop and yard traversal passed")
	await frames(160)
	assert(app.arrival>0 and app.customer.position.z>-5)
	var rig = app.visitor.rig
	var head = rig.find_bone("Head")
	var before = rig.get_bone_pose_rotation(head)
	await frames(15)
	assert(not before.is_equal_approx(rig.get_bone_pose_rotation(head)))
	var contact = app.props.stool
	contact.position = app.customer.position+Vector3(-0.78,0.26,0)
	contact.linear_velocity = Vector3(3.5,0,0)
	await frames(12)
	assert(app.visitor.fall_time>0)
	await frames(32)
	assert(app.visitor.blend>0.9 and app.visitor.bones.size()==7)
	await frames(122)
	assert(app.visitor.blend==0 and app.visitor.bones.is_empty() and app.arrival>0)
	print("NPC walking, breathing, head movement, joint physics and recovery passed")
	app.enter(3)
	app.ui.accept(0)
	assert(game.active().job==0)
	app.enter(0)
	for face in 2:
		if face==1:
			key(KEY_F)
		button(MOUSE_BUTTON_LEFT,true)
		for i in 12:
			move(Vector2(0,-85 if i%2==0 else 85))
			await frames(1)
		button(MOUSE_BUTTON_LEFT,false)
	print("Job quality ",game.active().sharp)
	assert(game.reward(game.active())>=85)
	key(KEY_ESCAPE)
	app.enter(3)
	app.ui.settle(game.job_index())
	assert(game.state.completed==1 and game.state.cash>=325)
	print("Manual job completed and paid")
	app.enter(1)
	app.ui.buy("knives",0)
	app.ui.change_tab(1)
	app.ui.buy("stones",1)
	app.ui.change_tab(2)
	app.ui.buy("materials",2)
	assert(app.parcel and app.parcel is RigidBody3D and game.state.orders.size()==3)
	app.leave()
	app.focus_item = app.parcel
	key(KEY_F)
	assert(app.carried==app.parcel)
	key(KEY_R)
	await frames(15)
	key(KEY_F)
	await frames(15)
	assert(not app.carried)
	app.parcel.position = Vector3(1.8,0.25,-1.3)
	app.parcel.rotation = Vector3.ZERO
	app.parcel.linear_velocity = Vector3.ZERO
	app.parcel.angular_velocity = Vector3.ZERO
	var vase = app.props.vase
	vase.position = Vector3(1.8,0.92,-1.3)
	vase.linear_velocity = Vector3.ZERO
	await frames(70)
	assert(vase.position.y>0.52)
	print("Stacked vase on parcel passed")
	app.enter(5)
	assert(game.state.orders.is_empty() and game.state.materials[2]==3)
	assert(game.state.knives.size()==2 and app.blocks.has(1))
	app.enter(4)
	app.ui.settle(1)
	assert(game.state.knives.size()==1)
	app.enter(2)
	app.ui.select_knife(0)
	assert(app.held)
	print("Ordering, parcel handling, delivery, material and sale passed")
	vase.position = Vector3(0,0.3,-1)
	await frames(60)
	assert(vase.position.y>0.12)
	vase.position = Vector3(0,-2,0)
	await frames(5)
	assert(vase.position.y>0)
	app.recover_objects()
	assert(app.blocks[0].position.y>1)
	button(MOUSE_BUTTON_RIGHT,true)
	button(MOUSE_BUTTON_RIGHT,false)
	await frames(65)
	assert(app.loose.size()==1 and game.active().is_empty())
	key(KEY_I)
	app.recover_knife(0)
	assert(app.loose.is_empty())
	app.ui.select_knife(0)
	assert(app.held)
	print("Physical props, falling, recovery, knife drop and retrieval passed")
	await test_placement_save()
	await test_slicing()
	assert(not app.sounds.playing)
	print("All sandbox checks passed")
	quit()

func test_slicing():
	app.reset_game()
	await frames(10)
	var knife = game.active()
	knife.zones = Edge.initial(84)
	knife.sharp = 84
	app.player.position = Vector3(-1.05,0.03,-1.15)
	await frames(3)
	app.camera.look_at(app.pieces[0].global_position)
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	await frames(28)
	assert(game.state.materials[0]==1 and app.pieces.size()==5)
	print("Physical slicing and material consumption passed")
	app.reset_game()
	await frames(5)
	app.camera.rotation = Vector3(0,PI/2,0)
	button(MOUSE_BUTTON_RIGHT,true)
	await frames(64)
	assert(app.charge>=1.0)
	button(MOUSE_BUTTON_RIGHT,false)
	await frames(65)
	assert(app.loose[0].node.has_meta("stuck"))
	assert(app.loose[0].node.freeze)
	print("Charged throw and embedding passed")


func test_placement_save():
	var block = app.blocks[1]
	block.position = Vector3(1.5,1.06,-2.65)
	block.rotation.y = 0.4
	await frames(5)
	var before = block.transform
	app.record_positions()
	assert(game.save(FILE))
	assert(game.load_game(FILE))
	app.populate()
	assert(app.blocks[1].transform.is_equal_approx(before))
	DirAccess.remove_absolute(FILE)
	print("Physical stone position and rotation restored from save")
