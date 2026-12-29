extends AudioStreamPlayer

const RATE = 24000
const DURATIONS = {"swing":0.32,"stroke":0.46,"success":0.25,"miss":0.36,"broken":0.39,"cut":0.22,"thud":0.21,"cash":0.28}
var sounds := {}

func build():
	var noise = RandomNumberGenerator.new()
	noise.seed = 702
	for id in DURATIONS:
		var duration = DURATIONS[id]
		var bytes = PackedByteArray()
		bytes.resize(int(duration * RATE)*2)
		var low = 0.0
		var phase = 0.0
		for i in bytes.size()/2:
			var t = float(i)/RATE
			var n = noise.randf_range(-1,1)
			low = lerpf(low,n,0.28)
			var rasp = n - low
			var v = 0.0
			match id:
				"swing":
					v = (low*0.5+rasp*0.06)*sin(PI*t/duration)**2
				"stroke":
					var speed = absf(cos(t*TAU/duration))
					phase += TAU*(390+120*speed+35*low)/RATE
					var grain = 0.75+0.18*sin(t*TAU*74)+0.07*sin(t*TAU*133)
					v = (rasp*0.25+low*0.34+sin(phase)*0.045)*speed*grain
					v *= minf(1.0,(duration-t)*60)
				"success","cash":
					var hz = 1380 if id == "success" else 920
					v = (sin(t*TAU*hz)+0.52*sin(t*TAU*hz*1.76))*0.19*exp(-16*t)
					v += rasp*0.18*exp(-80*t)
					if id == "cash" and t > 0.07:
						v += sin(t*TAU*1270)*0.18*exp(-18*(t-0.07))
				"miss":
					phase += TAU*(500-850*t)/RATE
					v = (rasp*0.48+sin(phase)*0.15)*exp(-14*t)
					if t > 0.12:
						v += sin(t*TAU*210)*0.38*exp(-22*(t-0.12))
				"broken":
					v = (n*0.58+sin(t*TAU*3300)*0.24)*exp(-35*t)
					for contact in [0.07,0.16,0.21]:
						if t > contact:
							v += sin(t*TAU*(1450+contact*4400))*0.25*exp(-36*(t-contact))
				"cut":
					v = (rasp*0.24+low*0.4)*exp(-19*t)
					if t > 0.055:
						v += sin(t*TAU*170)*0.36*exp(-31*(t-0.055))
				"thud":
					v = (sin(t*TAU*104)*0.5+low*0.3)*exp(-21*t)
			bytes.encode_s16(i*2,roundi(clampf(v*minf(1,t*440),-1,1)*32767))
		var wave = AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = RATE
		wave.data = bytes
		sounds[id] = wave

func sound(id: String, level: float):
	if level <= 0:
		return
	volume_db = linear_to_db(level)
	stream = sounds[id]
	play()
