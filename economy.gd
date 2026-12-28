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
		"skills": [], "totems": [], "equipped": [], "materials": [1,0,0,0],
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
	if not restored is Dictionary or not restored.has_all(state.keys()):
		return false
	for key in ["cash","xp","stone","active","completed"]:
		restored[key] = int(restored[key])
	for key in ["knives","stones","totems","equipped","skills","materials"]:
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
	for group in ["skills","equipped"]:
		var catalog = DATA.skills if group == "skills" else DATA.totems
		for id in state[group]:
			if catalog[id].effect == key:
				total += int(catalog[id].value)
	return total

func value(k: Dictionary, sharp := -1) -> int:
	if k.broken:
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
	var gain = stone.gain + effect("gain") + (effect("chain") if k.chain >= 2 else 0)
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

func buy(group: String, id: int) -> bool:
	var item = DATA[group][id]
	if state.cash < item.price or state.xp < item.get("unlock",0):
		return false
	if group in ["stones","totems"] and id in state[group]:
		return false
	state.cash -= item.price
	match group:
		"knives":
			state.knives.append(new_knife(id,20))
			state.active = state.knives.size()-1
		"materials":
			state.materials[id] += 1
		_:
			state[group].append(id)
	return true

func accept(id: int) -> bool:
	for k in state.knives:
		if k.job == id:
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
		state.active = mini(index,state.knives.size()-1)
	return cash

func learn(id: int) -> bool:
	var skill = DATA.skills[id]
	if id in state.skills or points() < skill.cost:
		return false
	if skill.needs >= 0 and skill.needs not in state.skills:
		return false
	state.skills.append(id)
	return true

func equip(id: int) -> bool:
	if id not in state.totems:
		return false
	if id in state.equipped:
		state.equipped.erase(id)
	elif state.equipped.size() < RULES.slots:
		state.equipped.append(id)
	else:
		return false
	return true

func cut(k: Dictionary, id: int) -> Dictionary:
	if k.broken or k.job >= 0 or state.materials[id] < 1:
		return {}
	var material = DATA.materials[id]
	var margin = k.sharp - material.need
	var quality = "미절단" if margin < 0 else ("깔끔한 절단" if margin >= 15 else "거친 절단")
	state.materials[id] -= 1
	var wear = mini(k.sharp, material.wear)
	k.sharp -= wear
	return {"quality":quality,"wear":wear,"margin":margin}

