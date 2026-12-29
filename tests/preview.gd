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
	app.leave()
	app.camera.position = Vector3(3.85,1.57,-6.7)
	app.camera.look_at(Vector3(3.85,1.2,-9.3))
	await capture("yard")
	app.camera.position = Vector3(3.4,1.57,-0.7)
	app.camera.look_at(Vector3(3.63,1.3,-2.7))
	app.walk_visitor(5)
	await capture("customer")
	app.open_menu(3)
	await capture("jobs")
	app.ui.decline()
	app.walk_visitor(4)
	app.walk_visitor(0.1)
	app.walk_visitor(4)
	await capture("customer2")
	quit()
