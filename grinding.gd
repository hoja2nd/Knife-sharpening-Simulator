extends "res://interaction.gd"

const FINISH = preload("res://finish.gdshader")
var side := 0
var angle := 18.0
var yaw := 0.0
var offset := Vector2.ZERO
var down := false
var tilt := false
var inspecting := false
var edge_points := []
var coverage := []
var time := 0.0
var actual_angle := 18.0
var finish: ShaderMaterial
var sound_cooldown := 0.0
var grinding_stone: RigidBody3D
var work_anchor: Node3D
var working := false

func begin_work(block: RigidBody3D):
	grinding_stone = block
	block.freeze = true
	work_anchor = group(block,Vector3.UP*0.023)
	var k = game.active()
	tool = blade(work_anchor,game.spec(k))
	edge_points = Edge.samples(game.spec(k))
	finish = ShaderMaterial.new()
	finish.shader = FINISH
	finish.set_shader_parameter("steel",SURFACES.metal[0])
	var mesh_node = tool.get_node("Blade")
	mesh_node.material_override = finish
	stone_wash = box(work_anchor,Vector3(0,0.0005,0),Vector3(0.245,0.0004,0.085),"c9d2c9")
	var wash = StandardMaterial3D.new()
	wash.albedo_color = Color("e2ece01c")
	wash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stone_wash.material_override = wash
	stone_wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	side = 0
	angle = Edge.ANGLE
	yaw = 0
	offset = Vector2.ZERO
	down = false
	tilt = false
	inspecting = false
	working = false
	time = 0
	camera.fov = 39
	camera.position = work_anchor.to_global(Vector3(-0.04,0.46,0.55))
	camera.look_at(work_anchor.global_position,work_anchor.global_basis.y)
	update_pose()
	ui.focus()

func end_work():
	down = false
	tilt = false
	grinding_stone.freeze = false
	grinding_stone = null
	work_anchor.free()
	work_anchor = null
	tool = null
	finish = null
	save()

func work_input(event: InputEvent):
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				down = event.pressed
			MOUSE_BUTTON_RIGHT:
				tilt = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					angle = clampf(angle+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1),0,55)
	elif event is InputEventMouseMotion:
		var delta = event.screen_relative*game.state.sensitivity
		if tilt:
			angle = clampf(angle-delta.y*0.12,0,55)
			yaw = clampf(yaw-delta.x*0.004,-0.95,0.95)
		else:
			var desired = offset+delta*0.00062
			move_blade(desired.clamp(Vector2(-0.24,-0.14),Vector2(0.24,0.14)))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F:
				side = 1-side
				down = false
				working = false
			KEY_Q:
				inspecting = not inspecting
				ui.inspect(inspecting)
			KEY_R:
				angle = Edge.ANGLE
				yaw = 0
				offset = Vector2.ZERO
				down = false
				working = false
	update_pose()
	ui.update_work()

func place_edge():
	var wobble = Edge.deviation(time,game.stability(game.active()))
	actual_angle = clampf(angle+wobble.z,0,55)
	var point = offset+Vector2(wobble.x,wobble.y)
	tool.transform = Edge.pose(edge_points,point,side,actual_angle,yaw,down)
	coverage = Edge.contact(edge_points,tool.transform)

func update_pose():
	place_edge()
	var zones = game.active().zones
	var maximum = game.spec(game.active()).max
	var values = PackedFloat32Array()
	for face in zones:
		for amount in face:
			values.append(amount/maximum)
	finish.set_shader_parameter("levels",values)
	finish.set_shader_parameter("coverage",PackedFloat32Array(coverage))
	finish.set_shader_parameter("face_index",side)
	finish.set_shader_parameter("inspect",inspecting)
	finish.set_shader_parameter("unsafe_angle",absf(actual_angle-Edge.ANGLE)>game.tolerance(DATA.stones[grinding_stone.get_meta("stone_id")]))

func move_blade(to: Vector2):
	var delta = to-offset
	var length = delta.length()
	var count = ceili(length/Edge.STEP)
	if count == 0:
		return
	if down:
		var k = game.active()
		var abrasive = DATA.stones[grinding_stone.get_meta("stone_id")]
		var start = offset
		var change = 0.0
		for i in count:
			offset = start+delta*((i+0.5)/count)
			place_edge()
			change += game.grind(k,abrasive,side,coverage,length/count,actual_angle)
		if change != 0:
			working = true
			stone_wash.position.x = clampf(to.x,-0.02,0.02)
			if sound_cooldown <= 0:
				play("stroke" if change>0 else "miss")
				sound_cooldown = 0.19
	offset = to

func tick_work(dt: float):
	time += dt
	sound_cooldown -= dt
	update_pose()
	ui.update_work()
	if working and sound_cooldown < -0.3:
		save()
		working = false
