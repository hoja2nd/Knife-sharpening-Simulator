extends AudioStreamPlayer

var sounds := {}

func build():
	var noise = RandomNumberGenerator.new()
	noise.seed = 702
	for id in ["stroke","success","miss","broken","cut","thud","cash"]:
		var duration = 0.46 if id == "stroke" else 0.28
		var samples = PackedFloat32Array()
		for i in int(duration * 24000):
			var t = i/24000.0
			var n = noise.randf_range(-1,1)
			var v = 0.0
			match id:
				"stroke":
					v = (n*0.22 + sin(t*TAU*280)*0.06) * absf(sin(t*TAU/duration))
				"success","cash":
					var hz = 1046 if id == "success" else 784
					v = (sin(t*TAU*hz)+0.48*sin(t*TAU*hz*1.5))*0.28*exp(-12*t)
				"miss":
					v = (n*0.34+sin(t*TAU*(200-310*t))*0.42)*exp(-14*t)
				"broken":
					v = (n+sin(t*TAU*4100))*0.46*exp(-16*t)
				"cut":
					v = (n*0.34+sin(t*TAU*630)*0.14)*exp(-18*t)
				"thud":
					v = sin(t*TAU*100)*0.61*exp(-19*t)
			samples.append(v*minf(1, t*300))
		var wave = AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 24000
		var bytes = PackedByteArray()
		bytes.resize(samples.size()*2)
		for i in samples.size():
			bytes.encode_s16(i*2,roundi(samples[i]*32767))
		wave.data = bytes
		sounds[id] = wave

func sound(id: String, level: float):
	if level <= 0:
		return
	volume_db = linear_to_db(level)
	stream = sounds[id]
	play()

