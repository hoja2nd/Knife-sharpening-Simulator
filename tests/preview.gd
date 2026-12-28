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
	app.enter(6)
	await capture("cut")
	app.open_menu(3)
	await capture("jobs")
	quit()

