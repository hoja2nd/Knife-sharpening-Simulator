extends SceneTree

func _initialize():
	run.call_deferred()

func capture(id: String):
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("build/"+id+".png")

func run():
	assert(OS.get_cmdline_user_args().has("test"))
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await capture("room")
	app.enter(0)
	await capture("work")
	var press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press)
	var move = InputEventMouseMotion.new()
	move.relative = Vector2(-80,-40)
	move.screen_relative = move.relative
	root.push_input(move)
	app.inspecting = true
	app.ui.inspect(true)
	await capture("inspect")
	app.leave()
	app.player.position = Vector3(0,0.02,2.45)
	app.camera.look_at(Vector3(-3.7,1.45,4.4))
	await capture("kitchen")
	app.camera.look_at(Vector3(4,1.1,3.4))
	await capture("living")
	app.player.position = Vector3(3.5,0.02,-0.6)
	app.walk_visitor(5)
	await physics_frame
	await physics_frame
	app.camera.look_at(app.customer.global_position+Vector3.UP*1.4)
	await capture("customer")
	assert(app.target==3)
	var interact = InputEventKey.new()
	interact.keycode = KEY_E
	interact.pressed = true
	root.push_input(interact)
	assert(app.station_id==3)
	await capture("jobs")
	quit()
