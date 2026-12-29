extends SceneTree

const Model = preload("res://economy.gd")
const TRIALS = 10000

func _initialize():
	var game = Model.new()
	game.rng.seed = 54321
	var attempts = 0
	var broken = 0
	var first_pay = 0
	var recovery = 0
	for i in TRIALS:
		game.reset()
		game.state.cash = 0
		while game.state.cash < 90:
			game.state.visit = 0
			assert(game.accept(0))
			var k = game.active()
			while not k.broken and k.sharp < 44:
				game.stroke(k)
				attempts += 1
			if k.broken:
				broken += 1
			var pay = game.settle(game.state.active)
			if game.state.cash == pay:
				first_pay += pay
			recovery += 1
			assert(game.state.cash >= 0)
	print("Starter 0 G → 90 G: %d runs, %.2f jobs, %.2f strokes, %d broken, mean first pay %.2f" % [
		TRIALS,float(recovery)/TRIALS,float(attempts)/TRIALS,broken,float(first_pay)/TRIALS])
	for goal in [68,84,100]:
		simulate(game,0,0,goal,false)
	simulate(game,5,3,160,false)
	simulate(game,5,3,160,true)
	simulate(game,5,4,160,true)
	quit()

func simulate(game, knife: int, stone: int, target: int, upgraded: bool):
	var broken = 0
	var strokes = 0
	var net = 0
	var bankrupt = 0
	for i in TRIALS:
		game.reset()
		game.state.knives.clear()
		game.state.active = -1
		game.state.xp = 300
		game.state.cash = int(Model.DATA.knives[knife].price)
		if upgraded:
			game.state.skills = [0,1,2,3,4,5,6,7]
		game.state.stone = stone
		assert(game.buy("knives",knife))
		game.unpack()
		game.state.active = 0
		var k = game.active()
		while not k.broken and k.sharp < target:
			game.stroke(k)
			strokes += 1
		if k.broken:
			broken += 1
		net += game.settle(0) - int(Model.DATA.knives[knife].price)
		assert(game.state.cash >= 0)
		if game.state.cash == 0:
			bankrupt += 1
	print("knife %d, stone %d, target %d, upgraded %s: broken %.2f%%, zero cash %.2f%%, %.2f strokes, mean net %.1f G" % [
		knife,stone,target,upgraded,broken*100.0/TRIALS,bankrupt*100.0/TRIALS,float(strokes)/TRIALS,float(net)/TRIALS])
