extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	assert(OS.get_cmdline_user_args().has("test"))
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	root.size = Vector2i(1280,800)
	for mode in ["walk","work"]:
		if mode == "work":
			app.enter(0)
		for i in 30:
			await process_frame
		var elapsed = []
		var start = Time.get_ticks_usec()
		for i in 150:
			if mode == "work":
				app.down = true
				app.move_blade(Vector2(0,0.035*sin(i*0.1)))
			await process_frame
			var now = Time.get_ticks_usec()
			elapsed.push_back((now-start)/1000.0)
			start = now
		elapsed.sort()
		print("%s 1280x800, 150 frames: median %.2f ms, p95 %.2f ms, %d draws" % [
			mode,elapsed[75],elapsed[142],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
