extends RefCounted

const DATA = preload("res://catalog.json").data
const RULES = DATA.rules
const SAVE = "user://workshop.json"
var state: Dictionary
var rng := RandomNumberGenerator.new()

func _init():
	rng.randomize()
	reset()

func reset():
	state = {
		"cash": 240, "xp": 0, "stones": [0], "stone": 0,
		"skills": [], "materials": [2,2,2,2], "orders": [], "visit": 0,
		"knives": [new_knife(0, 20)], "active": 0, "completed": 0,
		"volume": 0.65, "shadows": true, "sensitivity": 1.0, "intro": true
	}

func new_knife(id: int, sharp: int, job := -1) -> Dictionary:
	return {"id": id, "sharp": sharp, "job": job, "broken": false,
		"strokes": 0, "failures": 0, "chain": 0}

func save(path := SAVE) -> bool:
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(state))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func load_game(path := SAVE) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var restored = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not restored is Dictionary:
		return false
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
		for key in ["id","sharp","job","strokes","failures","chain"]:
			knife[key] = int(knife[key])
	state = restored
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

func reward(k: Dictionary, sharp := -1) -> int:
	if k.broken:
		return 0
	var job = DATA.jobs[k.job]
	var level = k.sharp if sharp < 0 else sharp
	if level < job.target:
		return 0
	return int(round(job.pay * (1 + (level - job.target) / spec(k).max) * (1 + effect("pay") / 100.0)))

func payout(k: Dictionary, sharp := -1) -> int:
	return value(k, sharp) if k.job < 0 else reward(k, sharp)

func prediction(k: Dictionary) -> Dictionary:
	var n = spec(k)
	var stone = DATA.stones[state.stone]
	var limit = mini(n.max, stone.limit)
	var ratio = k.sharp / n.max
	var bonus = effect("bonus") + (effect("refine") if ratio >= 0.8 else 0)
	var raw = RULES.base - n.difficulty - RULES.curve * ratio ** 2 + stone.bonus
	var chance = clampi(roundi(raw + bonus), RULES.min, RULES.cap)
	var gain = stone.gain + effect("gain")
	var loss = maxi(1, stone.loss - effect("loss"))
	var risk = RULES.streak[mini(k.failures, RULES.streak.size()-1)]
	risk += RULES.break_curve * ratio ** 2
	risk = clampf(risk * stone.stress * (100 - effect("guard")) / 100.0, 0, 100)
	return {"ready": not k.broken and k.sharp < limit, "chance": chance,
		"bonus":bonus, "gain":mini(gain, limit-k.sharp), "loss":mini(loss,k.sharp),
		"risk":risk, "break_chance":risk * (100-chance) / 100.0, "limit": limit}

func stroke(k: Dictionary) -> String:
	var p = prediction(k)
	if not p.ready:
		return ""
	k.strokes += 1
	if rng.randf() * 100 < p.chance:
		k.sharp += p.gain
		k.failures = 0
		k.chain += 1
		state.xp += 1
		return "success"
	k.sharp -= p.loss
	k.chain = 0
	k.failures += 1
	if rng.randf() * 100 < p.risk:
		k.broken = true
		return "broken"
	return "miss"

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
	k.sharp -= wear
	return {"quality":quality,"wear":wear,"ratio":ratio}
