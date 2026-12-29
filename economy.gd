extends RefCounted

const Edge = preload("res://edge.gd")
const DATA = preload("res://catalog.json").data
const RULES = DATA.rules
const SAVE = "user://workshop.json"
var state: Dictionary
var protected_save := false

func _init():
	reset()

func reset():
	state = {
		"cash": 240, "xp": 0, "stones": [0], "stone": 0,
		"version": 2, "placements": {}, "skills": [], "materials": [2,2,2,2], "orders": [], "visit": 0,
		"knives": [new_knife(0, 20)], "active": 0, "completed": 0,
		"volume": 0.65, "shadows": true, "sensitivity": 1.0, "intro": true
	}

func new_knife(id: int, sharp: int, job := -1) -> Dictionary:
	return {"id": id, "sharp": sharp, "job": job, "broken": false,
		"zones":Edge.initial(sharp),"best":float(sharp),"earned":0.0}

func save(path := SAVE) -> bool:
	if protected_save:
		return false
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(state))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func load_game(path := SAVE) -> bool:
	if not FileAccess.file_exists(path):
		return false
	protected_save = true
	var restored = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not restored is Dictionary:
		return false
	if int(restored.get("version",1)) > 2:
		return false
	if not restored.has("version"):
		var backup = path+".v1.bak"
		if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(path,backup) != OK:
			return false
		restored.version = 2
		restored.placements = {}
	if restored.has("totems"):
		var prices = [130,150,210,240,320]
		for id in restored.totems:
			if int(id) in range(prices.size()):
				restored.cash += prices[int(id)]
		restored.erase("totems")
		restored.erase("equipped")
		restored.orders = []
		restored.visit = int(restored.completed)
		for i in restored.materials.size():
			restored.materials[i] += 1
	if not restored.has_all(state.keys()):
		return false
	for order in restored.orders:
		order.id = int(order.id)
	restored.visit = int(restored.visit)
	for key in ["cash","xp","stone","active","completed"]:
		restored[key] = int(restored[key])
	for key in ["knives","stones","skills","materials"]:
		if not restored[key] is Array:
			return false
		if key != "knives":
			for i in restored[key].size():
				restored[key][i] = int(restored[key][i])
	for knife in restored.knives:
		for key in ["id","sharp","job"]:
			knife[key] = int(knife[key])
		if not knife.has("zones"):
			knife.zones = Edge.initial(knife.sharp)
			knife.best = float(knife.sharp)
			knife.earned = 0.0
		for old_key in ["strokes","chain","failures"]:
			knife.erase(old_key)
		if knife.zones.size()!=Edge.SIDES or knife.zones.any(func(face): return face.size()!=Edge.ZONES):
			return false
		knife.sharp = roundi(Edge.evaluate(knife.zones).quality)
	state = restored
	protected_save = false
	return true

func active() -> Dictionary:
	return state.knives[state.active] if state.active >= 0 else {}

func spec(k: Dictionary) -> Dictionary:
	return DATA.knives[k.id]

func points() -> int:
	var available = int(state.xp / RULES.xp_step)
	for id in state.skills:
		available -= int(DATA.skills[id].cost)
	return available

func effect(key: String) -> int:
	var total = 0
	for id in state.skills:
		if DATA.skills[id].effect == key:
			total += int(DATA.skills[id].value)
	return total

func value(k: Dictionary, sharp := -1) -> int:
	if k.broken or k.job >= 0:
		return 0
	var n = spec(k)
	var level = k.sharp if sharp < 0 else sharp
	var ratio = level / n.max
	var progress = (ratio + RULES.value_curve * ratio ** 3) / (1 + RULES.value_curve)
	var price = n.price * 0.5 + (n.top - n.price * 0.5) * progress
	return int(round(price + maxf(0, price - n.price) * effect("sale") / 100.0))

func assessment(k: Dictionary, job_id: int) -> Dictionary:
	var job = DATA.jobs[job_id]
	var info = Edge.evaluate(k.zones)
	var flaws = info.uneven + info.balance
	var penalty = maxf(0,flaws-job.tolerance)*job.eyes
	var score = maxf(0,info.quality-penalty)
	var satisfaction = clampi(roundi(100*score/job.target),0,100)
	return {"score":score,"satisfaction":satisfaction,"penalty":penalty,"accepted":score>=job.target and not k.broken}

func reward(k: Dictionary) -> int:
	var job = DATA.jobs[k.job]
	var grade = assessment(k,k.job)
	if not grade.accepted:
		return 0
	return roundi(job.pay * (1 + (grade.score-job.target)/spec(k).max) * (1 + effect("pay")/100.0))

func payout(k: Dictionary) -> int:
	return value(k) if k.job < 0 else reward(k)

func stability(k: Dictionary) -> float:
	return Edge.stability(effect("steady")+effect("refine"),spec(k).difficulty)

func tolerance(stone: Dictionary) -> float:
	return stone.range + effect("guard")

func grind(k: Dictionary, stone: Dictionary, side: int, coverage: Array, distance: float, angle: float) -> float:
	if k.broken or distance<=0:
		return 0.0
	var error = absf(angle-Edge.ANGLE)
	var safe = tolerance(stone)
	var limit = minf(spec(k).max,stone.limit)
	var rate = stone.rate * (1+effect("gain")/100.0) * (1.0-0.32*error/safe)
	if error > safe:
		rate = -stone.loss * (1-effect("loss")/100.0) * minf(1.5,(error-safe)/4.0)
	var change = 0.0
	for i in Edge.ZONES:
		var old = k.zones[side][i]
		var amount = rate * distance * 8.0 * coverage[i]
		var next = clampf(old+amount,0,maxf(limit,old))
		k.zones[side][i] = next
		change += next-old
	if change != 0:
		var info = Edge.evaluate(k.zones)
		k.sharp = roundi(info.quality)
		if info.mean > k.best:
			k.earned += (info.mean-k.best)/6
			k.best = info.mean
			state.xp += int(k.earned)
			k.earned -= int(k.earned)
	return change

func ordered(group: String, id: int) -> bool:
	for order in state.orders:
		if order.group == group and order.id == id:
			return true
	return false

func buy(group: String, id: int) -> bool:
	if group not in ["knives","stones","materials"] or id < 0 or id >= DATA[group].size():
		return false
	var item = DATA[group][id]
	if item.get("job_only",false) or state.cash < item.price or state.xp < item.get("unlock",0):
		return false
	if group == "stones" and (id in state.stones or ordered(group,id)):
		return false
	state.cash -= item.price
	state.orders.append({"group":group,"id":id})
	return true

func unpack():
	for order in state.orders:
		match order.group:
			"knives":
				state.knives.append(new_knife(order.id,20))
			"materials":
				state.materials[order.id] += 1
			"stones":
				state.stones.append(order.id)
	state.orders.clear()

func job_index() -> int:
	for i in state.knives.size():
		if state.knives[i].job >= 0:
			return i
	return -1

func visitor_job() -> int:
	var index = job_index()
	if index >= 0:
		return state.knives[index].job
	for offset in DATA.visits.size():
		var id = DATA.visits[(state.visit+offset)%DATA.visits.size()]
		if state.xp >= DATA.knives[DATA.jobs[id].knife].unlock:
			return id
	return 0

func next_visitor():
	while DATA.visits[state.visit%DATA.visits.size()] != visitor_job():
		state.visit += 1
	state.visit += 1

func accept(id: int) -> bool:
	if job_index() >= 0 or id != visitor_job():
		return false
	var job = DATA.jobs[id]
	if state.xp < DATA.knives[job.knife].unlock:
		return false
	state.knives.append(new_knife(job.knife,job.start,id))
	state.active = state.knives.size()-1
	return true

func settle(index: int) -> int:
	var k = state.knives[index]
	var cash = payout(k)
	if k.job >= 0:
		next_visitor()
	if k.job >= 0 and cash > 0:
		state.xp += RULES.job_xp
		state.completed += 1
	state.cash += cash
	state.knives.remove_at(index)
	if state.knives.is_empty():
		state.active = -1
	elif state.active > index:
		state.active -= 1
	elif state.active == index:
		state.active = -1
	return cash

func learn(id: int) -> bool:
	var skill = DATA.skills[id]
	if id in state.skills or points() < skill.cost:
		return false
	if skill.needs >= 0 and skill.needs not in state.skills:
		return false
	state.skills.append(id)
	return true

func cutting_power(k: Dictionary) -> float:
	return k.sharp * spec(k).get("power",1.0)

func cut(k: Dictionary, id: int, force: float, fresh: bool) -> Dictionary:
	if k.broken or (fresh and state.materials[id] < 1):
		return {}
	var item = DATA.materials[id]
	var power = cutting_power(k) * force
	var ratio = power / item.need
	var quality = "미절단"
	if ratio >= 1.0:
		quality = "깔끔한 절단" if ratio >= 1.3 else "절단"
	elif ratio >= 0.45:
		quality = "얕은 절단"
	if fresh:
		state.materials[id] -= 1
	var wear = mini(k.sharp,item.wear)
	for side in k.zones:
		for i in Edge.ZONES:
			side[i] = maxf(0,side[i]-wear)
	k.sharp = roundi(Edge.evaluate(k.zones).quality)
	return {"quality":quality,"wear":wear,"ratio":ratio}
