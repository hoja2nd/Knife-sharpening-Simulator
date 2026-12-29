extends SceneTree

const Model = preload("res://economy.gd")
const Edge = preload("res://edge.gd")

func _initialize():
	var m = Model.new()
	for id in [0,1,2,3,4]:
		var stone = Model.DATA.stones[id]
		var k = m.new_knife(0,20)
		var distance = 0.0
		for i in 100:
			for side in 2:
				m.grind(k,stone,side,[1,1,1,1,1,1,1,1],0.05,18)
				distance += 0.05
			if k.sharp>=44:
				break
		assert(k.sharp>=44)
		assert(k.sharp<=stone.limit)
		print("%s: paired travel %.2f m, quality %d, value %d G" % [stone.name,distance,k.sharp,m.value(k)])
	for id in Model.DATA.jobs.size():
		var job = Model.DATA.jobs[id]
		var item = m.new_knife(job.knife,job.start,id)
		var max_value = Model.DATA.knives[job.knife].max
		item.zones = Edge.initial(max_value)
		assert(m.reward(item)>=job.pay)
	print("All 12 contracts achievable with an appropriate stone")
	quit()
