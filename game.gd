extends "res://grinding.gd"

var station_id := -1
var resume_work := false
var resume_block: RigidBody3D
var target := -1
var saved_camera: Transform3D
var drawer_open := false
var save_timer := 0.0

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
	setup_physics()
	spawn()
	populate()
	show_walk()

func spawn():
	player.position = Vector3(0,0.03,-0.36)
	camera.position = player.position+Vector3.UP*1.57
	camera.rotation = Vector3(-0.1,0,0)
	camera.fov = 72
	target = -1

func apply_settings():
	sunlight.shadow_enabled = game.state.shadows
	get_viewport().msaa_3d = Viewport.MSAA_2X if game.state.shadows else Viewport.MSAA_DISABLED

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and not test_mode and mode in ["walk","work"]:
		open_menu(-1)

func close_game():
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
	update_target()

func leave():
	if mode == "work":
		end_work()
		camera.transform = saved_camera
		camera.fov = 72
	if station_id == 2:
		drawer_open = false
	resume_work = false
	show_walk()

func open_menu(id: int):
	if mode == "work":
		resume_work = id == 8
		resume_block = grinding_stone
		end_work()
		camera.transform = saved_camera
		camera.fov = 72
	charge = -1
	if held:
		held.hide()
	station_id = id
	mode = "menu"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.menu(id)

func enter(id: int):
	match id:
		0:
			if held:
				focus()
			else:
				open_menu(2)
		2:
			drawer_open = true
			open_menu(2)
		3:
			if arrival>0 and visitor.fall_time<=0 and not departing:
				open_menu(3)
		5:
			unpack()
		6:
			fill_samples()
			ui.notify("재료 재고   ·   종이 %d   오이 %d   사과 %d   밧줄 %d" % game.state.materials)
		_:
			open_menu(id)

func focus(block: RigidBody3D = stone):
	if resume_work and resume_block:
		block = resume_block
	if not held or not block or carried:
		return
	if camera.position.distance_to(block.position)>3.4:
		ui.notify("숫돌이 멀리 있습니다. 숫돌에 다가가거나 I에서 작업대로 옮기세요.")
		return
	if block.global_basis.y.dot(Vector3.UP)<0.93:
		ui.notify("숫돌을 평평하게 놓거나 보관함에서 위치를 복구하세요")
		return
	resume_work = false
	saved_camera = camera.transform
	mode = "work"
	station_id = 0
	held.hide()
	charge = -1
	swing = 0
	if not test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game.state.intro = false
	begin_work(block)

func handover():
	visitor.handover(false)

func send_visitor():
	visitor.handover(true)
	departing = true
	arrival = 0

func walk_visitor(dt: float):
	visitor.tick(dt)
	var open = absf(camera.position.z+5)<1.8 and absf(camera.position.x-3.85)<1.6
	open = open or absf(customer.position.z+5)<1.8
	door.rotation.y = move_toward(door.rotation.y,1.52 if open else 0,dt*3.5)
	var near = absf(camera.position.z-0.47)<1.65 and absf(camera.position.x)<1.55
	room_door.position.x = move_toward(room_door.position.x,2.2 if near else 0,dt*4.8)
	drawer.position.z = move_toward(drawer.position.z,0.79 if drawer_open else 0.43,dt*2.5)

func interact():
	if swing>0 or charge>=0:
		return
	if carried:
		if carried == parcel:
			unpack()
		else:
			drop_object()
		return
	if focus_item == parcel and parcel:
		unpack()
	elif focus_item and focus_item.has_meta("stone_id") and held:
		focus(focus_item)
	elif focus_item and focus_item.has_meta("knife"):
		for item in loose:
			if item.node == focus_item:
				pickup(item)
				return
	elif target>=0:
		enter(target)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if mode == "walk":
				open_menu(-1)
			elif mode == "menu" and resume_work:
				focus()
			else:
				leave()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_TAB:
			if mode != "menu":
				open_menu(8)
			elif station_id == 8:
				if resume_work:
					focus()
				else:
					leave()
			return
	if mode == "work":
		work_input(event)
	elif mode == "walk":
		walk_input(event)

func walk_input(event):
	if event is InputEventMouseMotion:
		if carried and Input.is_physical_key_pressed(KEY_R):
			carry_basis = Basis(Vector3.UP,-event.relative.x*0.012)*Basis(Vector3.RIGHT,-event.relative.y*0.012)*carry_basis
		else:
			var sensitivity = 0.0024*game.state.sensitivity
			camera.rotation.y -= event.relative.x*sensitivity
			camera.rotation.x = clampf(camera.rotation.x-event.relative.y*sensitivity,-1.25,1.2)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_I:
				open_menu(2)
			KEY_E:
				interact()
			KEY_F:
				move_object()
			KEY_R:
				if carried:
					carry_basis = Basis(Vector3.UP,PI/2)*carry_basis
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not carried:
			swing_blade()
		elif event.button_index == MOUSE_BUTTON_RIGHT and (held or carried) and swing<=0:
			if event.pressed:
				charge = 0
			elif carried:
				drop_object(0.0 if charge<DROP_TIME else 2.0+charge*7.0)
			else:
				release_knife()
		elif carried and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			carry_distance = clampf(carry_distance+(0.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.12),0.68,1.95)

func _physics_process(dt):
	if not player:
		return
	if mode == "walk":
		move_player(dt)
		handle_motion(dt)
	elif mode == "work":
		tick_work(dt)
	walk_visitor(dt)
	physics_objects(dt)
	save_timer += dt
	if save_timer>3.0:
		save_timer = 0
		save()

func move_player(dt: float):
	var input = Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	var motion = input.normalized().rotated(Vector3.UP,camera.rotation.y)*3.6
	player.velocity.x = motion.x
	player.velocity.z = motion.z
	player.velocity.y = -1.0 if player.is_on_floor() else player.velocity.y-9.8*dt
	player.move_and_slide()
	for i in player.get_slide_collision_count():
		var hit = player.get_slide_collision(i)
		if hit.get_collider() is RigidBody3D and not hit.get_collider().freeze:
			hit.get_collider().apply_central_force(-hit.get_normal()*motion.length()*2.5)
	if player.position.y < -0.5:
		spawn()
	walk_time += motion.length()*dt*3.2
	camera.position = player.position+Vector3.UP*(1.57+0.015*sin(walk_time) if input.length() else 1.57)
	update_target()

func update_target():
	var nearest = -1
	var score = 0.76
	var item = null
	var ray = PhysicsRayQueryParameters3D.create(camera.position,camera.position-camera.basis.z*2.8,3)
	var hit = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.collider is RigidBody3D:
		item = hit.collider
	for id in LOCATIONS.size():
		if id == 5 or (id == 3 and (arrival<=0 or departing or visitor.fall_time>0)):
			continue
		var offset = LOCATIONS[id]-camera.position
		var alignment = -camera.basis.z.dot(offset.normalized())
		if offset.length()<3.4 and alignment>score:
			score = alignment
			nearest = id
	if nearest != target or focus_item != item:
		target = nearest
		focus_item = item
		ui.prompt(target)

func reset_game():
	game.reset()
	apply_settings()
	spawn()
	populate()
	show_walk()
	save()
