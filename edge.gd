extends RefCounted

const ZONES = 8
const SIDES = 2
const STONE_SIZE = Vector2(0.285,0.12)
const ANGLE = 18.0
const BAND = 0.006
const STEP = 0.003
const LENGTHS = {"nakiri":0.19,"petty":0.13,"santoku":0.18,"chef":0.22,"yanagi":0.265,"moon":0.23,"cleaver":0.22,"fillet":0.21,"tanto":0.19,"scrap":0.16,"glass":0.14,"lid":0.095}

static func initial(value: float) -> Array:
	var sides = []
	for i in SIDES:
		var face = []
		face.resize(ZONES)
		face.fill(value)
		sides.append(face)
	return sides

static func evaluate(zones: Array) -> Dictionary:
	var averages = []
	var uneven = 0.0
	for side in zones:
		var sum = 0.0
		for number in side:
			sum += number
		var mean = sum / ZONES
		averages.append(mean)
		for number in side:
			uneven += absf(number-mean)/(SIDES*ZONES)
	var balance = absf(averages[0]-averages[1])
	var mean = (averages[0]+averages[1])*0.5
	return {"mean":mean,"faces":averages,"uneven":uneven,"balance":balance,
		"quality":maxf(0,mean-uneven*0.42-balance*0.32)}

static func width_of(shape: String) -> float:
	if shape == "cleaver":
		return 0.084
	return 0.031 if shape in ["petty","yanagi","fillet"] else 0.049

static func profile(shape: String) -> Array:
	if shape == "glass":
		return [Vector2(0,-0.1),Vector2(0.16,-0.5),Vector2(0.77,-0.35),Vector2(1,0.18),Vector2(0.37,0.49),Vector2(0.08,0.32)]
	var tip = {"nakiri":0.83,"petty":0.24,"santoku":0.42,"chef":0.08,"yanagi":0.03,"moon":0.16,"cleaver":0.89,"fillet":0.17,"tanto":0.21,"scrap":0.36}[shape]
	var square = shape in ["nakiri","cleaver"]
	var outline = [
		Vector2(0,-0.5),Vector2(0.65,-0.5),Vector2(0.96 if square else 0.81,-0.47),
		Vector2(1,tip-0.5),Vector2(0.984 if square else 0.87,0.44 if square else 0.2),
		Vector2(0.7,0.47 if square else 0.39),Vector2(0.36,0.494),Vector2(0,0.5)]
	if shape == "scrap":
		outline[2] = Vector2(0.74,-0.32)
		outline[4] = Vector2(0.8,0.48)
		outline[5] = Vector2(0.64,0.37)
	return outline

static func samples(kind: Dictionary) -> Array:
	var shape = kind.shape
	var length = LENGTHS[shape]
	var width = width_of(shape)
	var line = [] if shape == "lid" else profile(shape).slice(3)
	var result = []
	for i in ZONES:
		var points = []
		for j in 5:
			var u = (i+(j+0.5)/5.0)/ZONES
			var x = (u-0.5)*length
			var z = 0.0
			if shape == "lid":
				z = sqrt(0.051**2-x*x)
			else:
				for n in line.size()-1:
					var a = line[n]
					var b = line[n+1]
					if u<=a.x and u>=b.x:
						z = lerpf(a.y,b.y,(u-a.x)/(b.x-a.x))*width
						break
			points.append(Vector3(x,0,z))
		result.append(points)
	return result

static func pose(points: Array, pos: Vector2, side: int, angle: float, yaw: float, down: bool) -> Transform3D:
	var tilt = deg_to_rad(angle if side == 0 else -angle)
	var basis = Basis(Vector3.UP,yaw+side*PI)*Basis(Vector3.RIGHT,tilt)
	var lowest = INF
	for zone in points:
		for point in zone:
			lowest = minf(lowest,(basis*point).y)
	var height = -lowest + (0.0 if down else 0.032)
	return Transform3D(basis,Vector3(pos.x,height,pos.y))

static func contact(points: Array, transform: Transform3D) -> Array:
	var weights = []
	for zone in points:
		var coverage = 0.0
		for point in zone:
			var p = transform*point
			if absf(p.x)<=STONE_SIZE.x/2 and absf(p.z)<=STONE_SIZE.y/2 and absf(p.y)<=BAND:
				coverage += 1.0/zone.size()
		weights.append(coverage)
	return weights

static func stability(skill: float, difficulty: float) -> float:
	return (1.0+difficulty*0.018)*maxf(0.2,1.0-skill/100.0)

static func deviation(time: float, stability_factor: float) -> Vector3:
	return Vector3(0.0014*sin(time*9.4),0.0012*cos(time*12.6),2.4*sin(time*5.4)+1.1*cos(time*8.1))*stability_factor
