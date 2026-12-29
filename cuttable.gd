extends MeshInstance3D

const MIN_VOLUME = 0.000018
const MIN_WIDTH = 0.012
const SKIN = ["e8e4d8","416735","ac362a","b69767"]
const INSIDE = ["f7f5e8","d2e7a2","ffdc99","debe8d"]
var kind: int
var faces := []
var fresh := true
var velocity := Vector3.ZERO
var bounds: AABB
var volume := 0.0
var resting := true

func build(id: int):
	kind = id
	var rings := []
	if id == 0:
		for z in [-0.125,0.125]:
			var ring = []
			for xy in [Vector2(-0.105,-0.009),Vector2(0.105,-0.009),Vector2(0.105,0.009),Vector2(-0.105,0.009)]:
				ring.append(Vector3(xy.x,xy.y,z))
			rings.append(ring)
	else:
		var profile = [[-0.14,0.032],[-0.125,0.041],[0.12,0.04],[0.14,0.028]]
		if id == 2:
			profile = [[-0.054,0.012],[-0.048,0.033],[-0.034,0.048],[0,0.056],[0.036,0.05],[0.049,0.034],[0.055,0.012]]
		elif id == 3:
			profile = [[-0.16,0.031],[0.16,0.031]]
		for section in profile:
			var ring = []
			for i in 16:
				var angle = TAU*i/16
				ring.append(Vector3(cos(angle)*section[1],sin(angle)*section[1],section[0]))
			rings.append(ring)
	faces.append([rings.front(),false])
	faces.append([rings.back(),false])
	for i in rings.size()-1:
		for j in rings[i].size():
			var next = (j+1)%rings[i].size()
			faces.append([[rings[i][j],rings[i][next],rings[i+1][next],rings[i+1][j]],false])
	rebuild()

func rebuild():
	var center = Vector3.ZERO
	var count = 0
	bounds = AABB(faces[0][0][0],Vector3.ZERO)
	for face in faces:
		for point in face[0]:
			bounds = bounds.expand(point)
			center += point
			count += 1
	center /= count
	volume = 0.0
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		var vertices = face[0]
		var color = Color(INSIDE[kind] if face[1] else SKIN[kind])
		var a = vertices[0]
		for j in range(1,vertices.size()-1):
			var b = vertices[j]
			var c = vertices[j+1]
			var normal = (b-a).cross(c-a)
			volume += absf(normal.dot(a-center))/6.0
			if normal.dot(a-center)<0:
				normal = -normal
			for point in [a,b,c]:
				surface.set_color(color)
				surface.set_normal(normal.normalized())
				surface.add_vertex(point)
	mesh = surface.commit()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.84
	material_override = mat

func hit(from: Vector3, to: Vector3, radius: float) -> Variant:
	var start = to_local(from)
	var end = to_local(to)
	var point = bounds.grow(radius).intersects_segment(start,end)
	if point == null:
		return null
	return to_global(point)

func split(world_point: Vector3, direction: Vector3, ratio: float) -> Array:
	var axis = (global_basis.inverse()*direction).normalized()
	var lo = INF
	var hi = -INF
	for face in faces:
		for point in face[0]:
			var d = axis.dot(point)
			lo = minf(lo,d)
			hi = maxf(hi,d)
	var depth = hi-lo
	var offset = clampf(axis.dot(to_local(world_point)),lo+depth*0.19,hi-depth*0.19)
	if ratio < 1:
		offset = hi-depth*lerpf(0.04,0.25,(ratio-0.45)/0.55)
	var halves = [[],[]]
	var border := []
	for face in faces:
		var clipped = [[],[]]
		var polygon = face[0]
		for i in polygon.size():
			var a = polygon[i]
			var b = polygon[(i+1)%polygon.size()]
			var da = axis.dot(a)-offset
			var db = axis.dot(b)-offset
			if da >= 0:
				clipped[0].append(a)
			if da <= 0:
				clipped[1].append(a)
			if da*db < 0:
				var crossing = a.lerp(b,da/(da-db))
				clipped[0].append(crossing)
				clipped[1].append(crossing)
				if not border.any(func(p): return p.distance_squared_to(crossing)<0.000000001):
					border.append(crossing)
			elif absf(da)<0.000001:
				border.append(a)
		for i in 2:
			if clipped[i].size()>=3:
				halves[i].append([clipped[i],face[1]])
	if border.size()<3:
		return [self]
	var center = Vector3.ZERO
	for point in border:
		center += point
	center /= border.size()
	var tangent = axis.cross(Vector3.UP if absf(axis.y)<0.9 else Vector3.RIGHT).normalized()
	var other = axis.cross(tangent)
	border.sort_custom(func(a,b): return atan2((a-center).dot(other),(a-center).dot(tangent)) < atan2((b-center).dot(other),(b-center).dot(tangent)))
	var pieces := []
	for i in 2:
		var piece = get_script().new()
		piece.kind = kind
		piece.fresh = false
		piece.faces = halves[i]
		piece.faces.append([border,true])
		piece.rebuild()
		var thickness = hi-offset if i == 0 else offset-lo
		if piece.volume < MIN_VOLUME or thickness < MIN_WIDTH or (ratio < 1 and i == 0):
			piece.free()
			continue
		get_parent().add_child(piece)
		piece.transform = transform
		piece.velocity = direction * (1 if i == 0 else -1) * (clampf(ratio*0.35,0.35,0.85) if ratio>=1 else 0.04)
		piece.velocity.y += 0.25
		piece.resting = false
		pieces.append(piece)
	queue_free()
	return pieces
