extends Node3D

const OAK = "b88f6e"
const DARK = "594739"
const BRASS = "ba9b71"
const STEEL = "a8b7bb"
const BLACK = "253235"
const IVORY = "fff1d5"
const TEAL = "334b49"

const DATA = preload("economy.gd").DATA
const NAMES = ["연마 작업대","주문 컴퓨터","개인 보관함","손님","칼 판매대","택배 상자","재료 선반"]
const LOCATIONS = [
	Vector3(0,1.15,-2.65),Vector3(-4.87,1.25,-2.55),Vector3(-4.88,1.12,1.65),
	Vector3(3.63,1.36,-2.7),Vector3(4.87,1.16,1.7),Vector3(4.64,0.25,-5.9),
	Vector3(0,1.3,4.6)
]
const DOOR = Vector3(3.85,0,-5)
const GATE = Vector3(3.85,0,-9.4)
var door: Node3D
var parcel: Node3D
var customer: Node3D
var animation: AnimationPlayer
var visitor_model: Node3D
const PEOPLE = [preload("res://assets/customer.glb"),preload("res://assets/farmer.glb")]
var client_item: Node3D
var materials := {}
var stations := []
var camera: Camera3D
var sunlight: DirectionalLight3D
var tool: Node3D
var stone: MeshInstance3D
var stone_wash: MeshInstance3D
const PROPS = {
	"plant":preload("res://assets/potted_plant_02.glb"),
	"stool":preload("res://assets/wooden_stool_01.glb"),
	"lamp":preload("res://assets/desk_lamp_arm_01.glb"),
	"box":preload("res://assets/cardboard_box_01.glb"),
	"jug":preload("res://assets/jug_01.glb"),
	"clock":preload("res://assets/wall_clock.glb"),
	"apple":preload("res://assets/food_apple_01.glb")
}
const SURFACES = {
	"wood":[preload("res://assets/oak_diff.jpg"),preload("res://assets/oak_normal.jpg"),null],
	"floor":[preload("res://assets/floor_diff.jpg"),preload("res://assets/floor_normal.jpg"),preload("res://assets/floor_rough.jpg")],
	"plaster":[preload("res://assets/plaster_diff.jpg"),preload("res://assets/plaster_normal.jpg"),preload("res://assets/plaster_rough.jpg")],
	"grit":[preload("res://assets/stone_diff.jpg"),preload("res://assets/stone_normal.jpg"),preload("res://assets/stone_rough.jpg")],
	"cloth":[preload("res://assets/cloth_diff.jpg"),preload("res://assets/cloth_normal.jpg"),null],
	"metal":[preload("res://assets/metal_color.jpg"),preload("res://assets/metal_normalgl.jpg"),preload("res://assets/metal_roughness.jpg")]
}
var random := RandomNumberGenerator.new()

func group(parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var node = Node3D.new()
	parent.add_child(node)
	node.position = pos
	node.rotation.y = yaw
	return node

func prop(parent: Node3D, id: String, pos: Vector3, size := 1.0, yaw := 0.0) -> Node3D:
	var object = PROPS[id].instantiate()
	parent.add_child(object)
	object.position = pos
	object.scale = Vector3.ONE*size
	object.rotation.y = yaw
	return object

func material(color: String, metal := 0.0, grain := "") -> StandardMaterial3D:
	var key = color + str(metal) + grain
	if not materials.has(key):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.metallic = metal
		mat.roughness = 0.32 if metal else 0.79
		if SURFACES.has(grain):
			var maps = SURFACES[grain]
			mat.albedo_texture = maps[0]
			mat.normal_enabled = true
			mat.normal_texture = maps[1]
			mat.normal_scale = 0.45 if grain != "grit" else 0.24
			mat.roughness_texture = maps[2]
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if grain == "wood":
				mat.uv1_scale = Vector3(1,0.7,1)
			elif grain == "plaster":
				mat.uv1_scale = Vector3(3,1,1)
			elif grain == "grit":
				mat.uv1_scale = Vector3(0.8,0.45,1)
		if grain == "glow":
			mat.emission_enabled = true
			mat.emission = Color(color)
			mat.emission_energy_multiplier = 0.48
		materials[key] = mat
	return materials[key]

func mesh(parent: Node3D, shape: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	parent.add_child(node)
	node.mesh = shape
	node.material_override = mat
	node.position = pos
	return node

func box(parent: Node3D, pos: Vector3, size: Vector3, color: String, grain := "", metal := 0.0) -> MeshInstance3D:
	var shape = BoxMesh.new()
	shape.size = size
	return mesh(parent,shape,pos,material(color,metal,grain))

func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, color: String, top := -1.0, metal := 0.0) -> MeshInstance3D:
	var shape = CylinderMesh.new()
	shape.top_radius = radius if top < 0 else top
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 20
	return mesh(parent,shape,pos,material(color,metal))

func ball(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var shape = SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 8
	var node = mesh(parent,shape,pos,material(color))
	node.scale = size
	return node

func letter(parent: Node3D, pos: Vector3, words: String, size: float, color := IVORY):
	var label = Label3D.new()
	parent.add_child(label)
	label.position = pos
	label.font_size = 54
	label.pixel_size = size/54.0
	label.text = words
	label.modulate = Color(color)
	label.outline_size = 0
	label.double_sided = false

func lighting():
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var panorama = PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://assets/garden.jpg")
	env.sky = Sky.new()
	env.sky.sky_material = panorama
	env.sky_rotation.y = 0.05
	env.background_energy_multiplier = 1.42
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f4f1e9")
	env.ambient_light_energy = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	var world = WorldEnvironment.new()
	add_child(world)
	world.environment = env
	sunlight = DirectionalLight3D.new()
	add_child(sunlight)
	sunlight.rotation_degrees = Vector3(-34,-161,0)
	sunlight.light_color = Color("fff7ef")
	sunlight.light_energy = 0.64
	sunlight.shadow_enabled = true
	sunlight.shadow_bias = 0.042
	sunlight.shadow_normal_bias = 1.1
	sunlight.directional_shadow_max_distance = 15
	for x in [-3.0,0.0,3.0]:
		for z in [-2.4,2.4]:
			var lamp = group(self,Vector3(x,3.2,z))
			cyl(lamp,Vector3(0,0.44,0),0.016,0.86,BLACK)
			cyl(lamp,Vector3.ZERO,0.31,0.32,BLACK,0.11)
			cyl(lamp,Vector3(0,-0.17,0),0.29,0.025,IVORY).material_override = material(IVORY,0,"glow")
			var light = OmniLight3D.new()
			lamp.add_child(light)
			light.position.y = -0.42
			light.omni_range = 5.4
			light.light_color = Color("ffe1bb")
			light.light_energy = 0.7

func room():
	var floor_mesh = PlaneMesh.new()
	floor_mesh.size = Vector2(12,10)
	var floor_mat = material("f2e8db",0,"floor")
	floor_mat.uv1_scale = Vector3(2.9,2.4,1)
	floor_mat.roughness = 0.84
	floor_mat.metallic_specular = 0.12
	mesh(self,floor_mesh,Vector3.ZERO,floor_mat)
	box(self,Vector3(0,4.05,0),Vector3(12.3,0.1,10.3),"e3d8c2")
	for i in 4:
		box(self,Vector3(0,3.9,i*3-4.5),Vector3(12.1,0.2,0.2),DARK,"wood")
	for side in 4:
		var width = 12.0 if side%2 == 0 else 10.0
		var wall = group(self,Vector3.ZERO,side*PI/2)
		wall.position = wall.basis.z * (-5 if side%2 == 0 else -6)
		if side == 0:
			box(wall,Vector3(0,3.71,0),Vector3(width,0.58,0.14),"f6f1e8","plaster")
			for x in [-5.25,2.2,5.45]:
				box(wall,Vector3(x,2.15,0),Vector3(1.5 if x < 0 else 1.1,2.6,0.14),"f6f1e8","plaster")
			box(wall,Vector3(3.85,2.94,0),Vector3(2.2,1.16,0.14),"f6f1e8","plaster")
			garden()
			window(wall)
		else:
			box(wall,Vector3(0,2.45,0),Vector3(width,3.1,0.14),"f6f1e8","plaster")
		if side == 0:
			box(wall,Vector3(-1.625,0.5,0),Vector3(8.75,1,0.16),DARK)
			box(wall,Vector3(5.475,0.5,0),Vector3(1.05,1,0.16),DARK)
		else:
			box(wall,Vector3(0,0.5,0),Vector3(width,1,0.16),DARK)
		for j in int(width*2):
			if side == 0 and j in range(17,22):
				continue
			box(wall,Vector3(j*0.5-width/2+0.25,0.5,0.09),Vector3(0.48,0.94,0.04),"927456","wood")
		for y in [0.1,1.02,3.75]:
			if side == 0 and y < 2:
				box(wall,Vector3(-1.625,y,0.1),Vector3(8.75,0.13,0.18),DARK,"wood")
				box(wall,Vector3(5.475,y,0.1),Vector3(1.05,0.13,0.18),DARK,"wood")
			else:
				box(wall,Vector3(0,y,0.1),Vector3(width,0.13,0.18),DARK,"wood")
		for x in [-width/2+0.12,width/2-0.12]:
			box(wall,Vector3(x,2.0,0.15),Vector3(0.22,4,0.25),DARK,"wood")
	box(self,Vector3(0,0.006,-1.95),Vector3(3.37,0.012,2.86),"8b968c","cloth")
	for z in [-3.32,-0.58]:
		box(self,Vector3(0,0.014,z),Vector3(3.31,0.005,0.018),"aa9b83")

func window(wall: Node3D):
	for x in range(-4,2):
		box(wall,Vector3(x,2.26,0.12),Vector3(0.09,2.5,0.21),DARK,"wood")
	for x in [-4.5,1.6]:
		box(wall,Vector3(x,2.26,0.12),Vector3(0.16,2.5,0.21),DARK)
	for y in [1.13,2.42,3.39]:
		box(wall,Vector3(-1.45,y,0.13),Vector3(6.17,0.09,0.21),DARK,"wood")
	box(wall,Vector3(-1.45,1.07,0.23),Vector3(6.3,0.08,0.47),OAK,"wood")
	for x in [-4.5,-2.45,-0.42,1.6]:
		box(wall,Vector3(x,2.26,0.13),Vector3(0.14,2.5,0.25),DARK,"wood")
	for x in [-3.47,-1.43,0.6]:
		for i in 5:
			box(wall,Vector3(x,3.36-i*0.066,0.28),Vector3(1.95,0.035,0.14),"ded2bc").rotation.x = -0.36
		var cord = box(wall,Vector3(x+0.89,2.94,0.34),Vector3(0.008,0.91,0.01),DARK)
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func contact(parent: Node3D, pos: Vector3, width: float, depth: float) -> MeshInstance3D:
	var shadow = PlaneMesh.new()
	shadow.size = Vector2(width,depth)
	var fade = StandardMaterial3D.new()
	fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color("10202262"),Color("10202200")])
	gradient.offsets = PackedFloat32Array([0.45,1])
	var tex = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5,0.5)
	tex.fill_to = Vector2(1,0.5)
	fade.albedo_texture = tex
	var patch = mesh(parent,shadow,pos,fade)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return patch

func plant(parent: Node3D,pos: Vector3, size: float):
	contact(parent,pos+Vector3.UP*0.007,0.82*size,0.82*size)
	prop(parent,"plant",pos,size,random.randf_range(-PI,PI))

func table(parent: Node3D, width: float, depth: float):
	contact(parent,Vector3.UP*0.021,width*1.5,depth*1.8)
	for x in [-1,1]:
		for z in [-1,1]:
			box(parent,Vector3(x*(width/2-0.1),0.46,z*(depth/2-0.1)),Vector3(0.075,0.92,0.075),BLACK,"metal")
	box(parent,Vector3(0,0.78,0),Vector3(width-0.12,0.2,depth-0.1),BLACK,"metal")
	box(parent,Vector3(0,0.95,0),Vector3(width,0.1,depth),OAK,"wood")
	box(parent,Vector3(0,0.19,0),Vector3(width-0.14,0.045,depth-0.14),"977251","wood")
	for x in [-0.25,0.25]:
		box(parent,Vector3(x*width,0.78,depth/2-0.04),Vector3(width*0.46,0.15,0.04),OAK,"wood")
		box(parent,Vector3(x*width,0.79,depth/2),Vector3(0.17,0.02,0.035),BLACK,"metal")
		for dx in [-0.066,0.066]:
			box(parent,Vector3(x*width+dx,0.79,depth/2-0.024),Vector3(0.018,0.02,0.032),BLACK)

func signboard(parent: Node3D, id: int, pos: Vector3):
	var board = group(parent,pos)
	box(board,Vector3.ZERO,Vector3(1.75,0.34,0.045),BLACK,"metal")
	box(board,Vector3(0,0,0.04),Vector3(1.68,0.29,0.025),TEAL)
	letter(board,Vector3(0,0,0.059),NAMES[id],0.155)
	for x in [-0.78,0.78]:
		box(board,Vector3(x,0,0.062),Vector3(0.012,0.012,0.01),STEEL)

func setup():
	random.seed = 197
	lighting()
	room()
	camera = Camera3D.new()
	add_child(camera)
	camera.fov = 72
	camera.near = 0.025
	for id in LOCATIONS.size():
		var yaw = [0,PI/2,PI/2,0,-PI/2,0,PI][id]
		var station = group(self,LOCATIONS[id]*Vector3(1,0,1),yaw)
		stations.append(station)
		if id not in [3,5]:
			table(station,3.1 if id == 0 else 2.55,1.15 if id == 0 else 1.0)
		if id in [1,2,4,6]:
			signboard(station,id,Vector3(0,2.47,-0.85 if id != 6 else 0))
	var bench = stations[0]
	for x in [-0.86,0.86]:
		box(bench,Vector3(x,3.42,-0.35),Vector3(0.02,1.14,0.02),DARK)
	signboard(bench,0,Vector3(0,2.86,-0.35))
	bench_details(bench)
	plant(self,Vector3(-3.8,0,-4.05),1.25)
	plant(self,Vector3(2.18,0,-4.24),0.86)
	plant(self,Vector3(3.9,0,4.13),1.1)
	plant(self,Vector3(-3.95,0,4.13),1.4)
	decorate()

func bench_details(bench: Node3D):
	box(bench,Vector3(0,1.006,0),Vector3(0.92,0.012,0.68),"455c58","cloth")
	box(bench,Vector3(0,1.025,0),Vector3(0.38,0.026,0.17),DARK,"wood")
	box(bench,Vector3(0,1.044,0),Vector3(0.345,0.012,0.147),BLACK,"metal")
	stone = box(bench,Vector3(0,1.073,0),Vector3(0.285,0.046,0.12),"87a497","grit")
	for x in [-0.155,0.155]:
		box(bench,Vector3(x,1.057,0),Vector3(0.024,0.022,0.14),BLACK,"metal")
		cyl(bench,Vector3(x,1.071,0),0.008,0.007,STEEL,0.008,0.35)
		box(bench,Vector3(x*1.19,1.04,0),Vector3(0.016,0.016,0.11),BRASS,"metal")
	contact(bench,Vector3(0,1.013,0),0.49,0.29)
	stone_wash = box(bench,Vector3(0,1.0964,0),Vector3(0.245,0.0005,0.085),"a5c1bd")
	var wash = StandardMaterial3D.new()
	wash.albedo_color = Color("cce6d31e")
	wash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wash.roughness = 0.5
	stone_wash.material_override = wash
	stone_wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water_tray = group(bench,Vector3(0.51,1,-0.09),-0.12)
	box(water_tray,Vector3(0,0.016,0),Vector3(0.34,0.03,0.28),STEEL,"metal",0.32)
	for x in [-1,1]:
		box(water_tray,Vector3(x*0.165,0.05,0),Vector3(0.012,0.09,0.28),STEEL,"metal",0.32)
		box(water_tray,Vector3(0,0.05,x*0.134),Vector3(0.32,0.09,0.012),STEEL,"metal",0.32)
	box(water_tray,Vector3(0,0.066,0),Vector3(0.314,0.003,0.254),"5e7b78","metal",0.2)
	prop(bench,"jug",Vector3(0.9,1,-0.16),1,-0.7)
	var lamp = prop(bench,"lamp",Vector3(-0.64,1,-0.34),0.78,-1.8)
	lamp.position.y += 0.069
	var task_light = OmniLight3D.new()
	bench.add_child(task_light)
	task_light.position = Vector3(-0.38,1.48,-0.17)
	task_light.omni_range = 1.55
	task_light.light_energy = 0.48
	task_light.light_color = Color("fff6e1")
	var towel = group(bench,Vector3(-0.49,1.014,0.19),0.17)
	for i in 3:
		box(towel,Vector3(0,0.009+i*0.014,0),Vector3(0.28,0.013,0.19),"deddd1","cloth")
	for i in 2:
		box(towel,Vector3(-0.08+i*0.024,0.044,0),Vector3(0.012,0.003,0.187),"789898","cloth")
	for i in 3:
		box(bench,Vector3(-0.86,1.026,-0.26+i*0.11),Vector3(0.26,0.05,0.085),["bf8252","c6b799","7c978b"][i],"grit")
	prop(bench,"stool",Vector3(-0.97,0,0.68),1.05,0.32)
	prop(bench,"box",Vector3(0.88,0.22,0.04),0.94,-0.14)
	for i in 3:
		box(bench,Vector3(-0.35,0.26+i*0.076,0),Vector3(0.66,0.066,0.41),"826d58","wood")
		box(bench,Vector3(-0.35,0.26+i*0.076,0.21),Vector3(0.16,0.037,0.012),IVORY)

func decorate():
	var shop = stations[1]
	var pc = group(shop,Vector3(0,1,-0.17))
	box(pc,Vector3(0,0.012,0),Vector3(0.31,0.024,0.22),BLACK,"metal")
	box(pc,Vector3(0,0.12,-0.04),Vector3(0.065,0.23,0.055),BLACK,"metal")
	box(pc,Vector3(0,0.34,0),Vector3(0.71,0.42,0.05),BLACK,"metal")
	box(pc,Vector3(0,0.34,0.027),Vector3(0.672,0.374,0.01),"243f47")
	letter(pc,Vector3(0,0.385,0.035),"공방 주문",0.071)
	letter(pc,Vector3(0,0.29,0.035),"E    상점 열기",0.044,"dae9c8")
	box(pc,Vector3(0,0.013,0.36),Vector3(0.46,0.026,0.135),BLACK)
	for i in 5:
		for j in 15:
			box(pc,Vector3((j-7)*0.028,0.028,0.31+i*0.024),Vector3(0.024,0.009,0.02),"5a6166")
	ball(pc,Vector3(0.32,0.017,0.37),Vector3(0.065,0.038,0.114),BLACK)
	box(pc,Vector3(0.74,0.2,0),Vector3(0.22,0.4,0.4),BLACK,"metal")
	for i in 6:
		box(pc,Vector3(0.74,0.11+i*0.019,0.203),Vector3(0.14,0.006,0.007),"151a1c")
	prop(shop,"jug",Vector3(-0.7,1,0.1),0.9,0.8)
	for i in 5:
		box(shop,Vector3(i*0.44-0.88,1.6,-0.75),Vector3(0.28,0.075,0.12),DATA.stones[i].color,"grit")
		box(shop,Vector3(i*0.44-0.88,1.54,-0.75),Vector3(0.31,0.04,0.15),DARK,"wood")
	for y in [1.49,1.95]:
		box(shop,Vector3(0,y,-0.7),Vector3(2.5,0.055,0.46),OAK,"wood")
		for x in [-1.1,1.1]:
			box(shop,Vector3(x,y-0.09,-0.77),Vector3(0.045,0.18,0.31),BLACK,"metal")
	for i in 4:
		prop(shop,"box",Vector3(-0.88+i*0.51,1.98,-0.76),0.66,0.12*(i-1))
	prop(shop,"box",Vector3(-0.8,0.22,0),1.05,0.1)
	prop(shop,"box",Vector3(-0.15,0.22,0),1.13,-0.1)
	prop(self,"clock",Vector3(2.24,2.65,-4.89),1.26)
	var chest = stations[2]
	wood_rack(chest,0.82)
	prop(chest,"box",Vector3(-0.78,0.22,0),0.9,-0.1)
	prop(chest,"box",Vector3(-0.26,0.22,0),0.87,0.12)
	for i in 3:
		box(chest,Vector3(0.62,0.25+i*0.074,0),Vector3(0.71,0.068,0.43),DARK,"wood")
		box(chest,Vector3(0.62,0.25+i*0.074,0.218),Vector3(0.17,0.036,0.009),IVORY)
	box(chest,Vector3(0,1.27,0),Vector3(2.24,0.53,0.85),DARK,"wood")
	for i in 3:
		box(chest,Vector3(0,1.1+i*0.17,0.43),Vector3(2.14,0.15,0.03),OAK,"wood")
		box(chest,Vector3(0,1.1+i*0.17,0.47),Vector3(0.25,0.036,0.065),BRASS)
	for x in [-0.91,0.91]:
		box(chest,Vector3(x,1.54,0),Vector3(0.08,0.025,0.85),BRASS)
	for x in [-0.98,0.98]:
		box(chest,Vector3(x,1.32,0.445),Vector3(0.06,0.42,0.03),BLACK,"metal")
	box(chest,Vector3(0,1.39,0.47),Vector3(0.11,0.14,0.045),BRASS,"metal")
	cyl(chest,Vector3(0,1.39,0.5),0.019,0.008,BLACK).rotation.x = PI/2
	parcel = prop(stations[5],"box",Vector3.ZERO,1.25,0.12)
	parcel.visible = false
	customer = group(self,GATE)
	var sale = stations[4]
	register(sale)
	prop(sale,"box",Vector3(0.64,0.22,0),1.1,-0.13)
	prop(sale,"box",Vector3(-0.22,0.22,0),0.85,0.27)
	box(sale,Vector3(0,1.025,0.08),Vector3(1.96,0.045,0.76),BLACK)
	box(sale,Vector3(0,1.05,0.08),Vector3(1.81,0.008,0.65),"7b3531","grit")
	for i in 4:
		cyl(sale,Vector3(0.77,1.057+i*0.008,0.25),0.036,0.008,BRASS)
	var shelf = stations[6]
	wood_rack(shelf,0.18)
	for i in 3:
		prop(shelf,"box",Vector3(0.72-i*0.65,0.22,0),1.06,0.12*i)
	for i in 4:
		var tag = group(shelf,Vector3(i*0.5-0.75,1.72,-0.17))
		box(tag,Vector3.ZERO,Vector3(0.38,0.24,0.02),"ede2c9")
		letter(tag,Vector3(0,0.044,0.013),DATA.materials[i].name,0.076,BLACK)
		letter(tag,Vector3(0,-0.046,0.013),"기준 %d" % DATA.materials[i].need,0.054,DARK)

func garden():
	box(self,Vector3(3.66,-0.07,-7.35),Vector3(5.1,0.14,4.7),"9b9786","grit")
	for i in 7:
		for j in 6:
			box(self,Vector3(1.51+i*0.72,0.006,-5.4-j*0.73),Vector3(0.705,0.02,0.713),"d0c7b3","grit")
	for x in [1.14,6.17]:
		for i in 9:
			box(self,Vector3(x,0.64,-5.3-i*0.53),Vector3(0.1,1.28,0.48),OAK,"wood")
		for y in [0.22,1.03]:
			box(self,Vector3(x, y,-7.4),Vector3(0.14,0.11,4.8),DARK,"wood")
	for i in 10:
		var x = 1.39+i*0.5
		if absf(x-3.85) > 0.9:
			box(self,Vector3(x,0.64,-9.76),Vector3(0.47,1.28,0.1),OAK,"wood")
	for x in [2.88,4.82]:
		box(self,Vector3(x,1.05,-9.76),Vector3(0.15,2.1,0.15),DARK,"wood")
	box(self,Vector3(3.85,2.08,-9.76),Vector3(2.12,0.13,0.16),DARK,"wood")
	for pos in [Vector3(1.72,0.02,-6.25),Vector3(1.72,0.02,-8.97),Vector3(5.63,0.02,-8.78)]:
		plant(self,pos,1.22)
	for x in [2.7,5.0]:
		box(self,Vector3(x,1.19,-5),Vector3(0.14,2.38,0.28),DARK,"wood")
	box(self,Vector3(3.85,2.35,-5),Vector3(2.4,0.13,0.28),DARK,"wood")
	door = group(self,Vector3(2.77,0,-5))
	box(door,Vector3(1.075,0.52,0),Vector3(2.15,1.04,0.065),OAK,"wood")
	for x in [0.04,2.11]:
		box(door,Vector3(x,1.15,0),Vector3(0.08,2.28,0.09),DARK,"wood")
	for y in [1.04,2.24]:
		box(door,Vector3(1.075,y,0),Vector3(2.15,0.08,0.09),DARK,"wood")
	box(door,Vector3(1.92,1.03,0.095),Vector3(0.037,0.24,0.09),BRASS,"metal")
	box(self,Vector3(3.85,0.025,-5.39),Vector3(1.7,0.025,0.64),"665b4d","cloth")

func build_customer(id: int):
	if visitor_model:
		visitor_model.free()
	visitor_model = PEOPLE[id%PEOPLE.size()].instantiate()
	customer.add_child(visitor_model)
	animation = visitor_model.get_node("AnimationPlayer")
	animation.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
	animation.play("walk")
	var skeleton = visitor_model.get_node("Armature/Skeleton3D")
	var attachment = BoneAttachment3D.new()
	attachment.bone_name = "RightHand"
	skeleton.add_child(attachment)
	client_item = group(attachment,Vector3(0,7.0,1.5))
	client_item.scale = Vector3.ONE*100
	var bag = group(client_item,Vector3(0,0.12,0))
	box(bag,Vector3.ZERO,Vector3(0.075,0.235,0.17),"836449","wood")
	box(bag,Vector3(0,0.076,0),Vector3(0.077,0.055,0.172),"ae8d64","wood")
	for side in [-1,1]:
		box(bag,Vector3(0,-0.155,side*0.054),Vector3(0.012,0.081,0.018),DARK)
	box(bag,Vector3(0,-0.192,0),Vector3(0.016,0.018,0.116),DARK)

func wood_rack(parent: Node3D, depth: float):
	for i in 10:
		box(parent,Vector3(0,1.21+i*0.105,-depth-0.055),Vector3(2.4,0.092,0.048),"785e4c","wood")
	for x in [-1.2,1.2]:
		box(parent,Vector3(x,1.68,-depth-0.02),Vector3(0.07,1.09,0.084),DARK,"wood")

func register(sale: Node3D):
	wood_rack(sale,0.82)
	var scale_stand = group(sale,Vector3(0,1.052,-0.12))
	box(scale_stand,Vector3(0,0.032,0),Vector3(0.42,0.062,0.25),BLACK,"metal")
	box(scale_stand,Vector3(0,0.083,0),Vector3(0.47,0.028,0.28),STEEL,"metal",0.42)
	box(scale_stand,Vector3(0,0.033,0.129),Vector3(0.18,0.046,0.009),"101918")
	letter(scale_stand,Vector3(0,0.031,0.135),"0.00 kg",0.032,"afce9b")
	var ledger = group(sale,Vector3(-0.62,1.057,0.13),-0.23)
	box(ledger,Vector3.ZERO,Vector3(0.32,0.018,0.255),DARK,"wood")
	for side in [-1,1]:
		box(ledger,Vector3(side*0.076,0.012,0),Vector3(0.147,0.009,0.245),IVORY)
		for i in 10:
			box(ledger,Vector3(side*0.076,0.017,0.02*i-0.09),Vector3(0.123,0.001,0.002),"b6a996")
	var pen = cyl(ledger,Vector3(0.04,0.022,0.01),0.005,0.16,TEAL)
	pen.rotation = Vector3(1.57,0.2,0)
	var bell = group(sale,Vector3(0.62,1.052,-0.12))
	cyl(bell,Vector3(0,0.01,0),0.07,0.02,BLACK)
	ball(bell,Vector3(0,0.026,0),Vector3(0.124,0.09,0.124),BRASS)
	cyl(bell,Vector3(0,0.076,0),0.012,0.021,BLACK)
	for i in 3:
		var paper = group(sale,Vector3(-0.76+i*0.74,1.69,-0.82),0.025)
		box(paper,Vector3.ZERO,Vector3(0.42,0.5,0.013),"e1d6bf")
		letter(paper,Vector3(0,0.12,0.01),DATA.knives[i*2].metal,0.056,DARK)
		letter(paper,Vector3(0,-0.07,0.01),"%d G" % DATA.knives[i*2].top,0.06,BLACK)

func blade(parent: Node3D, kind: Dictionary) -> Node3D:
	var knife = group(parent,Vector3.ZERO)
	var length = {"nakiri":0.19,"petty":0.13,"santoku":0.18,"chef":0.22,"yanagi":0.265,"moon":0.23,"cleaver":0.22,"fillet":0.21,"tanto":0.19,"scrap":0.16,"glass":0.14,"lid":0.095}[kind.shape]
	var width = 0.031 if kind.shape in ["petty","yanagi","fillet"] else 0.049
	if kind.shape == "cleaver":
		width = 0.084
	var tip = {"nakiri":0.83,"petty":0.24,"santoku":0.42,"chef":0.08,"yanagi":0.03,"moon":0.16,"cleaver":0.89,"fillet":0.17,"tanto":0.21,"scrap":0.36,"glass":0.04,"lid":0.7}[kind.shape]
	var square = kind.shape in ["nakiri","cleaver"]
	var profile = [
		Vector2(0,-0.5),Vector2(0.65,-0.5),Vector2(0.96 if square else 0.81,-0.47),
		Vector2(1,tip-0.5),Vector2(0.984 if square else 0.87,0.44 if square else 0.2),
		Vector2(0.7,0.47 if square else 0.39),Vector2(0.36,0.494),Vector2(0,0.5)]
	if kind.shape == "lid":
		cyl(knife,Vector3.ZERO,0.051,0.003,STEEL,0.051,0.46).name = "Blade"
		cyl(knife,Vector3(0,0.002,0),0.046,0.002,"849097",0.046,0.4)
		var tab = cyl(knife,Vector3(-0.012,0.005,0),0.016,0.004,STEEL)
		tab.scale.x = 1.6
		cyl(knife,Vector3(-0.024,0.008,0),0.009,0.003,BLACK)
		return knife
	if kind.shape == "scrap":
		profile[2] = Vector2(0.74,-0.32)
		profile[4] = Vector2(0.8,0.48)
		profile[5] = Vector2(0.64,0.37)
	if kind.shape == "glass":
		profile = [Vector2(0,-0.1),Vector2(0.16,-0.5),Vector2(0.77,-0.35),Vector2(1,0.18),Vector2(0.37,0.49),Vector2(0.08,0.32)]
	var steel = SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [-1,1]:
		var center = Vector3(0.42*length,0.0016*face,0)
		for i in profile.size():
			var a = edge_point(profile[i],length,width,face)
			var b = edge_point(profile[(i+1)%profile.size()],length,width,face)
			var inner_a = a.lerp(center,0.24)
			var inner_b = b.lerp(center,0.24)
			inner_a.y = face*0.0015
			inner_b.y = face*0.0015
			var tint = "e6eef1" if i >= 3 and i <= 6 else "adb6bc"
			for v in [a,b,inner_b,a,inner_b,inner_a]:
				steel.set_color(Color(tint))
				steel.set_uv(Vector2(v.x/length,v.z/width+0.5))
				steel.add_vertex(v)
			for v in [inner_a,inner_b,center]:
				steel.set_color(Color("929ca3" if kind.shape == "moon" else "b7c1c8"))
				steel.set_uv(Vector2(v.x/length,v.z/width+0.5))
				steel.add_vertex(v)
	steel.generate_normals()
	var polish = material("ffffff",0.2,"metal").duplicate()
	polish.vertex_color_use_as_albedo = true
	polish.cull_mode = BaseMaterial3D.CULL_DISABLED
	polish.normal_enabled = false
	polish.roughness_texture = null
	polish.roughness = 0.7
	polish.metallic_specular = 0.21
	if kind.shape == "glass":
		polish.albedo_color = Color("8fc8b9")
	elif kind.shape == "scrap":
		polish.albedo_color = Color("a5866c")
	var blade_mesh = mesh(knife,steel.commit(),Vector3(-length/2,0,0),polish)
	blade_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade_mesh.name = "Blade"
	if kind.shape == "glass":
		return knife
	var grip = group(knife,Vector3(-length/2,0,-0.006))
	var handle = CylinderMesh.new()
	handle.top_radius = 0.012
	handle.bottom_radius = 0.014
	handle.height = 0.114
	handle.radial_segments = 8
	var wood = mesh(grip,handle,Vector3(-0.071,0,0),material(kind.handle,0,"wood"))
	wood.rotation.z = -PI/2
	wood.scale.x = 0.82
	for x in [-0.01,-0.13]:
		var ring = cyl(grip,Vector3(x,0,0),0.014,0.012,BRASS,0.014,0.4)
		ring.rotation.z = PI/2
		ring.scale.x = 0.84
	for x in [-0.03,-0.069,-0.108]:
		cyl(grip,Vector3(x,0,0),0.0032,0.023,BRASS)
	return knife

func edge_point(point: Vector2, length: float, width: float, face: float) -> Vector3:
	return Vector3(point.x*length,face*0.0015 if point.y < -0.4 else 0,point.y*width)

func show_tool(kind: Dictionary, stone_color: String):
	if tool:
		tool.free()
	stone.material_override = material(Color(stone_color).lightened(0.28).to_html(),0,"grit")
	tool = blade(stations[0],kind)
	tool.position = Vector3(0,1.106,0)
	tool.rotation.x = 0.38
	var blade_shadow = contact(tool,Vector3(0,-0.008,0.003),0.29,0.066)
	blade_shadow.rotation.x = -0.38
