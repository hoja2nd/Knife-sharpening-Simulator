extends SceneTree

var app
var errors := 0

func _initialize():
	run.call_deferred()

func check(node: Control):
	if not node.is_visible_in_tree():
		return
	if node is ScrollContainer:
		var content = app.ui.menu_body
		if content.size.x > node.size.x+1:
			report("Menu content wider than scroll area",content)
		return
	var rect = node.get_global_rect()
	if not root.get_visible_rect().grow(1).encloses(rect):
		report("Outside viewport",node)
	for child in node.get_children():
		if child is Control:
			check(child)

func report(reason: String,node: Control):
	errors += 1
	push_error("%s %s %s %s" % [reason,node.get_path(),node.get_global_rect(),root.get_visible_rect()])

func inspect_layout():
	for i in 3:
		await process_frame
	check(app.ui.root)
	var panels = []
	for child in app.ui.root.get_children():
		if child is PanelContainer and child.visible:
			for previous in panels:
				if previous.intersects(child.get_global_rect()):
					report("Overlapping panels",child)
			panels.append(child.get_global_rect())

func run():
	assert(OS.get_cmdline_user_args().has("test"))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	for resolution in [Vector2i(800,450),Vector2i(1280,1024),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size = resolution
		app.show_walk()
		await inspect_layout()
		app.enter(0)
		await inspect_layout()
		app.enter(6)
		await inspect_layout()
		for id in [-1,1,2,3,4,5,7,8]:
			app.open_menu(id)
			await inspect_layout()
			if id in [1,5]:
				app.ui.change_tab(1)
				await inspect_layout()
			if id == 1:
				app.ui.change_tab(2)
				await inspect_layout()
		print("Layout checked at ",root.size," (logical ",root.get_visible_rect().size,")")
		app.leave()
	quit(1 if errors else 0)
