extends Node3D

const OAK = "b87946"
const DARK = "583723"
const BRASS = "d7a362"
const STEEL = "a8b7bb"
const BLACK = "253235"
const IVORY = "fff1d5"
const TEAL = "21484c"
const FLOOR = -0.025
const DATA = preload("economy.gd").DATA
const NAMES = ["연마 작업대","상점","개인 보관함","의뢰 게시판","칼 판매대","기술 · 토템","절삭 시험대"]
const LOCATIONS = [
	Vector3(0,1.15,-2.65),Vector3(-4.87,1.25,-2.55),Vector3(-4.88,1.12,1.65),
	Vector3(3.85,1.6,-4.84),Vector3(4.87,1.16,1.7),Vector3(0,1.3,4.6),
	Vector3(4.87,1.18,-2.55)
]
var materials := {}
var stations := []
var camera: Camera3D
var sunlight: DirectionalLight3D
var lamps := []
var tool: Node3D
var stone: MeshInstance3D
var test_item: Node3D
var wood: NoiseTexture2D
var grit: NoiseTexture2D
var random := RandomNumberGenerator.new()

func group(parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var node = Node3D.new()
	parent.add_child(node)
	node.position = pos
	node.rotation.y = yaw
	return node

func texture(scale: float, stretch: float) -> NoiseTexture2D:
	var noise = FastNoiseLite.new()
	noise.frequency = scale
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var result = NoiseTexture2D.new()
	result.noise = noise
	result.width = 256
	result.height = 256
	result.seamless = true
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(0.59,0.59,0.59),Color.WHITE])
	result.color_ramp = gradient
	result.noise.domain_warp_enabled = stretch > 1.0
	result.noise.domain_warp_amplitude = 20
	if stretch > 1.0:
		result.height = 64
	return result

func material(color: String, metal := 0.0, grain := "") -> StandardMaterial3D:
	var key = color + str(metal) + grain
	if not materials.has(key):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.metallic = metal
		mat.roughness = 0.32 if metal else 0.79
		if grain:
			mat.albedo_texture = wood if grain == "wood" else grit
			mat.uv1_scale = Vector3(1,4,1) if grain == "wood" else Vector3(2,2,2)
		if grain == "glow":
			mat.albedo_texture = null
			mat.emission_enabled = true
			mat.emission = Color(color)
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
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("acdbeb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e0e9ff")
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	var world = WorldEnvironment.new()
	add_child(world)
	world.environment = env
	sunlight = DirectionalLight3D.new()
	add_child(sunlight)
	sunlight.rotation_degrees = Vector3(-48,-35,0)
	sunlight.light_color = Color("fff0d7")
	sunlight.light_energy = 1.25
	sunlight.shadow_enabled = true
	sunlight.shadow_bias = 0.015
	sunlight.shadow_normal_bias = 0.75
	sunlight.directional_shadow_max_distance = 22
	for x in [-3.0,0.0,3.0]:
		for z in [-2.4,2.4]:
			var lamp = group(self,Vector3(x,3.2,z))
			cyl(lamp,Vector3(0,0.44,0),0.016,0.86,BLACK)
			cyl(lamp,Vector3.ZERO,0.43,0.34,TEAL,0.13)
			cyl(lamp,Vector3(0,-0.17,0),0.405,0.025,IVORY).material_override = material(IVORY,0,"glow")
			var light = OmniLight3D.new()
			lamp.add_child(light)
			light.position.y = -0.42
			light.omni_range = 5.4
			light.light_color = Color("ffe1bb")
			light.light_energy = 1.25
			lamps.append(light)

func room():
	for i in 20:
		for j in 3:
			var plank = box(self,Vector3(j*4-4,FLOOR,0.5*i-4.75),Vector3(3.995,0.05,0.496),
				["c38d5a","bc8254","d19967","c9915b"][random.randi_range(0,3)],"wood")
			plank.rotation.y = PI * random.randi_range(0,1)
	box(self,Vector3(0,4.05,0),Vector3(12.3,0.1,10.3),"e3d8c2")
	for i in 6:
		box(self,Vector3(0,3.9,i*2-5),Vector3(12.1,0.2,0.2),DARK,"wood")
	for side in 4:
		var width = 12.0 if side%2 == 0 else 10.0
		var wall = group(self,Vector3.ZERO,side*PI/2)
		wall.position = wall.basis.z * (-5 if side%2 == 0 else -6)
		if side == 0:
			box(wall,Vector3(0,3.71,0),Vector3(width,0.58,0.14),TEAL)
			for x in [-5.25,3.8]:
				box(wall,Vector3(x,2.15,0),Vector3(1.5 if x < 0 else 4.4,2.6,0.14),TEAL)
			window(wall)
		else:
			box(wall,Vector3(0,2.45,0),Vector3(width,3.1,0.14),TEAL)
		box(wall,Vector3(0,0.5,0),Vector3(width,1,0.16),DARK)
		for j in int(width*2):
			box(wall,Vector3(j*0.5-width/2+0.25,0.5,0.09),Vector3(0.48,0.94,0.04),OAK,"wood")
		for y in [0.1,1.02,3.75]:
			box(wall,Vector3(0,y,0.1),Vector3(width,0.13,0.18),DARK,"wood")
		for x in [-width/2+0.12,width/2-0.12]:
			box(wall,Vector3(x,2.0,0.15),Vector3(0.22,4,0.25),DARK,"wood")
	for x in [-2.0,2.0]:
		box(self,Vector3(x,0.012,0),Vector3(0.035,0.01,5.9),BRASS)
	box(self,Vector3(0,0.006,-1.0),Vector3(3.95,0.012,3.9),"3f6562","grit")
	for z in [-2.83,0.83]:
		box(self,Vector3(0,0.014,z),Vector3(3.9,0.005,0.035),BRASS)

func window(wall: Node3D):
	for x in range(-4,2):
		box(wall,Vector3(x,2.26,0.12),Vector3(0.09,2.5,0.21),DARK,"wood")
	for x in [-4.5,1.6]:
		box(wall,Vector3(x,2.26,0.12),Vector3(0.16,2.5,0.21),DARK)
	for y in [1.13,2.42,3.39]:
		box(wall,Vector3(-1.45,y,0.13),Vector3(6.17,0.09,0.21),DARK,"wood")
	for i in 22:
		var mountain = cyl(wall,Vector3(i*2-22,-1,-18-random.randf_range(1,8)),6,random.randf_range(7,17),"82a7ac",0)
		mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var haze = material("80a6b6" if i%2 else "93b8bf").duplicate()
		haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mountain.material_override = haze
	var greenery = []
	for color in ["366864","4a8171","82a877"]:
		var leaves = material(color).duplicate()
		leaves.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		greenery.append(leaves)
	for i in 35:
		var tree = group(wall,Vector3(random.randf_range(-12,10),-0.2,-random.randf_range(3,13)))
		cyl(tree,Vector3.UP,0.08,3,DARK)
		for j in 3:
			var branch = cyl(tree,Vector3(0,0.94+j*0.78,0),1.15-j*0.23,1.97,DARK,0)
			branch.material_override = greenery[i%3]
			branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func contact(parent: Node3D, pos: Vector3, width: float, depth: float):
	var shadow = PlaneMesh.new()
	shadow.size = Vector2(width,depth)
	var fade = StandardMaterial3D.new()
	fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color("10202262"),Color.TRANSPARENT])
	gradient.offsets = PackedFloat32Array([0.45,1])
	var tex = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5,0.5)
	tex.fill_to = Vector2(1,0.5)
	fade.albedo_texture = tex
	mesh(parent,shadow,pos,fade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func plant(parent: Node3D,pos: Vector3, size: float):
	var pot = group(parent,pos)
	pot.scale = Vector3.ONE * size
	contact(pot,Vector3.UP*0.016,0.85,0.85)
	cyl(pot,Vector3(0,0.22,0),0.18,0.44,"b75436",0.26)
	cyl(pot,Vector3(0,0.43,0),0.29,0.08,"d8814e")
	for i in 15:
		var stem = group(pot,Vector3(0,0.4,0),i*2.4)
		stem.rotation.z = random.randf_range(-1.1,-0.15)
		ball(stem,Vector3(0,0.42,0),Vector3(0.23,random.randf_range(0.62,1.15),0.075),["63954c","83a04b","3b764b"][i%3])

func table(parent: Node3D, width: float, depth: float):
	contact(parent,Vector3.UP*0.021,width*1.5,depth*1.8)
	for x in [-1,1]:
		for z in [-1,1]:
			box(parent,Vector3(x*(width/2-0.1),0.46,z*(depth/2-0.1)),Vector3(0.115,0.92,0.115),DARK,"wood")
	box(parent,Vector3(0,0.78,0),Vector3(width-0.12,0.2,depth-0.1),DARK,"wood")
	box(parent,Vector3(0,0.94,0),Vector3(width,0.12,depth),OAK,"wood")
	box(parent,Vector3(0,0.19,0),Vector3(width-0.14,0.06,depth-0.14),OAK,"wood")
	for x in [-0.25,0.25]:
		box(parent,Vector3(x*width,0.78,depth/2-0.04),Vector3(width*0.46,0.15,0.04),OAK,"wood")
		box(parent,Vector3(x*width,0.79,depth/2),Vector3(0.18,0.03,0.04),BRASS)

func signboard(parent: Node3D, id: int, pos: Vector3):
	var board = group(parent,pos)
	box(board,Vector3.ZERO,Vector3(1.94,0.42,0.07),DARK,"wood")
	box(board,Vector3(0,0,0.04),Vector3(1.85,0.34,0.025),BLACK)
	letter(board,Vector3(0,0,0.059),NAMES[id],0.185)
	for x in [-0.8,0.8]:
		box(board,Vector3(x,0,0.062),Vector3(0.035,0.035,0.01),BRASS).rotation.z = PI/4

func setup():
	random.seed = 197
	wood = texture(0.05,4)
	grit = texture(0.65,1)
	lighting()
	room()
	camera = Camera3D.new()
	add_child(camera)
	camera.fov = 72
	camera.near = 0.025
	for id in LOCATIONS.size():
		var yaw = [0,PI/2,PI/2,0,-PI/2,PI,-PI/2][id]
		var station = group(self,LOCATIONS[id]*Vector3(1,0,1),yaw)
		stations.append(station)
		if id != 3:
			table(station,3.1 if id == 0 else 2.55,1.15 if id == 0 else 1.0)
		if id > 0:
			signboard(station,id,Vector3(0,2.64,-0.75 if id != 3 and id != 5 else 0))
	var bench = stations[0]
	for x in [-0.86,0.86]:
		box(bench,Vector3(x,3.42,-0.35),Vector3(0.02,1.14,0.02),DARK)
	signboard(bench,0,Vector3(0,2.86,-0.35))
	box(bench,Vector3(0,1.012,0),Vector3(1.38,0.025,0.95),BLACK,"grit")
	box(bench,Vector3(0,1.052,0),Vector3(0.66,0.056,0.31),DARK,"wood")
	stone = box(bench,Vector3(0,1.118,0),Vector3(0.55,0.076,0.23),"507873","grit")
	contact(bench,Vector3(0,1.157,0),0.48,0.18)
	for x in [-0.29,0.29]:
		box(bench,Vector3(x,1.09,0),Vector3(0.028,0.04,0.26),BRASS)
	cyl(bench,Vector3(0.95,1.1,-0.16),0.22,0.2,STEEL,0.25,0.6)
	cyl(bench,Vector3(0.95,1.201,-0.16),0.22,0.005,"4d9baf")
	box(bench,Vector3(-0.99,1.049,0.13),Vector3(0.48,0.09,0.38),"d8c6a5","grit")
	for i in 3:
		box(bench,Vector3(-1.32,1.026,-0.34+i*0.083),Vector3(0.35,0.05,0.07),["9e6245","b1ad9c","668778"][i],"grit")
	plant(self,Vector3(-3.8,0,-4.05),1.55)
	plant(self,Vector3(2.25,0,-4.29),1.35)
	plant(self,Vector3(3.9,0,4.13),1.75)
	plant(self,Vector3(-3.95,0,4.13),1.4)
	decorate()

func decorate():
	var shop = stations[1]
	for i in 6:
		var knife = blade(shop,DATA.knives[i])
		knife.position = Vector3(i*0.37-0.92,1.08,0)
		knife.rotation.y = PI/2
		box(shop,Vector3(knife.position.x,1.02,0),Vector3(0.21,0.04,0.7),BLACK)
	for i in 5:
		box(shop,Vector3(i*0.44-0.88,1.6,-0.58),Vector3(0.34,0.095,0.22),DATA.stones[i].color,"grit")
	box(shop,Vector3(0,1.5,-0.65),Vector3(2.5,0.1,0.45),OAK,"wood")
	var chest = stations[2]
	box(chest,Vector3(0,1.27,0),Vector3(2.24,0.53,0.85),DARK,"wood")
	for i in 3:
		box(chest,Vector3(0,1.1+i*0.17,0.43),Vector3(2.14,0.15,0.03),OAK,"wood")
		box(chest,Vector3(0,1.1+i*0.17,0.47),Vector3(0.25,0.036,0.065),BRASS)
	for x in [-0.91,0.91]:
		box(chest,Vector3(x,1.54,0),Vector3(0.08,0.025,0.85),BRASS)
	var board = stations[3]
	box(board,Vector3(0,1.61,0),Vector3(2.75,1.51,0.14),DARK,"wood")
	box(board,Vector3(0,1.61,0.08),Vector3(2.61,1.38,0.04),"bc8654","grit")
	for i in 6:
		var note = group(board,Vector3((i%3-1)*0.8,1.94-i/3*0.65,0.12))
		note.rotation.z = random.randf_range(-0.07,0.07)
		box(note,Vector3.ZERO,Vector3(0.52,0.53,0.012),IVORY)
		ball(note,Vector3(0,0.22,0.02),Vector3.ONE*0.054,"c64730")
		letter(note,Vector3(0,0.09,0.02),DATA.jobs[i].client,0.077,BLACK)
		for j in 4:
			box(note,Vector3(0,-0.02-j*0.05,0.012),Vector3(0.35,0.012,0.005),"aa9476")
	var sale = stations[4]
	box(sale,Vector3(0,1.07,0),Vector3(1.96,0.12,0.78),BLACK)
	box(sale,Vector3(0,1.145,0),Vector3(1.81,0.04,0.65),"7b3531","grit")
	for i in 4:
		cyl(sale,Vector3(0.61,1.18+i*0.02,0.1),0.088,0.02,BRASS)
	var tech = stations[5]
	for i in 5:
		var figure = group(tech,Vector3(i*0.44-0.88,1,0))
		cyl(figure,Vector3(0,0.05,0),0.15,0.1,DARK)
		cyl(figure,Vector3(0,0.23,0),0.07,0.26,BRASS,0.12)
		ball(figure,Vector3(0,0.39,0),Vector3.ONE*0.24,["a8c2b2","709b52","d4633c","966948","4d92a0"][i])
		letter(figure,Vector3(0,0.39,0.12),DATA.totems[i].name,0.095)
	box(stations[6],Vector3(0,1.02,0),Vector3(1.3,0.045,0.8),"cda66b","wood")
	for x in [-0.55,0.55]:
		box(stations[6],Vector3(x,1.047,0),Vector3(0.012,0.005,0.72),DARK)


func blade(parent: Node3D, kind: Dictionary) -> Node3D:
	var knife = group(parent,Vector3.ZERO)
	var length = {"nakiri":0.39,"petty":0.28,"santoku":0.4,"chef":0.46,"yanagi":0.56,"moon":0.49}[kind.shape]
	var width = 0.055 if kind.shape in ["petty","yanagi"] else 0.094
	var tip = {"nakiri":0.81,"petty":0.28,"santoku":0.52,"chef":0.08,"yanagi":0.04,"moon":0.19}[kind.shape]
	var end = 0.99 if kind.shape == "nakiri" else 0.79
	var curve = 0.03 if kind.shape == "nakiri" else 0.12
	var profile = [
		Vector3(0,0,-0.5), Vector3(0.65,0,-0.5), Vector3(end,0,-0.48),
		Vector3(1,0,tip-0.5), Vector3(0.98 if kind.shape == "nakiri" else 0.84,0,0.47-curve), Vector3(0.48,0,0.48),
		Vector3(0,0,0.5)]
	var steel = SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [-1,1]:
		var center = Vector3(0.42*length,0.007*face,0)
		for i in profile.size():
			var a = profile[i] * Vector3(length,0,width)
			var b = profile[(i+1)%profile.size()] * Vector3(length,0,width)
			a.y = 0.005*face if i < 3 else 0.0
			b.y = 0.005*face if (i+1)%profile.size() < 3 else 0.0
			var inner_a = a.lerp(center,0.26)
			var inner_b = b.lerp(center,0.26)
			var edge = i >= 3 and i <= 5
			var tint = "ebf8ff" if edge else "99aeba"
			for v in [a,b,inner_b,a,inner_b,inner_a]:
				steel.set_color(Color(tint))
				steel.add_vertex(v)
			for v in [inner_a,inner_b,center]:
				steel.set_color(Color("748993" if kind.shape == "moon" else "a5b7bf"))
				steel.add_vertex(v)
	steel.generate_normals()
	var polish = StandardMaterial3D.new()
	polish.vertex_color_use_as_albedo = true
	polish.cull_mode = BaseMaterial3D.CULL_DISABLED
	polish.metallic = 0.55
	polish.roughness = 0.42
	var blade_mesh = mesh(knife,steel.commit(),Vector3(-length/2,0,0),polish)
	blade_mesh.name = "Blade"
	var grip = group(knife,Vector3(-length/2,0,-0.009))
	box(grip,Vector3(-0.139,0,0),Vector3(0.23,0.037,0.053),kind.handle,"wood")
	box(grip,Vector3(-0.014,0,0),Vector3(0.038,0.042,0.058),BRASS,"",0.45)
	box(grip,Vector3(-0.256,0,0),Vector3(0.016,0.039,0.055),BLACK)
	for x in [-0.07,-0.14,-0.21]:
		cyl(grip,Vector3(x,0,0),0.006,0.04,BRASS)
	return knife

func show_tool(kind: Dictionary, stone_color: String, cutting: bool, broken: bool):
	if tool:
		tool.free()
	if test_item:
		test_item.free()
	stone.material_override = material(stone_color,0,"grit")
	tool = blade(stations[6 if cutting else 0],kind)
	tool.position = Vector3(0,1.39,0.11) if cutting else Vector3(0,1.165,0)
	tool.rotation.x = 0.95 if cutting else 0.35
	if broken:
		tool.get_node("Blade").rotation.y = -0.68
		tool.get_node("Blade").position.z -= 0.085

func sample(id: int):
	if test_item:
		test_item.free()
	test_item = group(stations[6],Vector3(0,1.05,0))
	for side in [-1,1]:
		var half = group(test_item,Vector3(0,0,side*0.09))
		match id:
			0:
				box(half,Vector3(0,0.002,0),Vector3(0.39,0.004,0.18),IVORY)
				for i in 5:
					box(half,Vector3(0,0.005,i*0.03-0.06),Vector3(0.27,0.001,0.004),"b5b5ae")
			1,3:
				var color = "3e813c" if id == 1 else "bd9a63"
				cyl(half,Vector3(0,0.05,0),0.05,0.18,color).rotation.x = PI/2
				if id == 1:
					cyl(half,Vector3(0,0.05,side*0.09),0.045,0.003,"c8e399").rotation.x = PI/2
				else:
					for j in 9:
						var strand = cyl(half,Vector3(0,0.05,j*0.02-0.08),0.052,0.012,DARK)
						strand.rotation.x = 1.35
			2:
				half.position.z = side*0.052
				ball(half,Vector3(0,0.104,0),Vector3(0.22,0.21,0.114),"c84431")
				cyl(half,Vector3(0,0.102,-side*0.052),0.097,0.003,"ffe3ad").rotation.x = PI/2
				if side == 1:
					cyl(half,Vector3(0,0.217,-0.05),0.011,0.055,DARK)
					ball(half,Vector3(0.03,0.23,-0.05),Vector3(0.08,0.025,0.035),"558c3b")

