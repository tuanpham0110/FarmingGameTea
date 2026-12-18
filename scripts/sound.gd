extends Node

var samples := {}
var rng := RandomNumberGenerator.new()
var ambience := AudioStreamPlayer.new()
var bird_at := 0.0
var foot_at := 0.0
var muted := false
var rain = AudioStreamPlayer.new()
var snip_at := 0.0

func _ready():
	rng.seed = 72306
	for name in ["leaves","water","coins","step","bird","wind","build","pluck","rain","snip","pump","basket"]:
		samples[name] = synth(name)
	add_child(rain)
	rain.stream = samples.rain
	rain.volume_db = -22
	if AudioServer.get_driver_name()!="Dummy":
		rain.play()
		rain.stream_paused = true
	add_child(ambience)
	ambience.stream = samples.wind
	ambience.volume_db = -28
	if AudioServer.get_driver_name()!="Dummy":
		ambience.play()

func synth(kind:String) -> AudioStreamWAV:
	var rate = 22050
	var seconds = {"bird":0.53,"water":0.76,"coins":0.53,"step":0.14,"leaves":0.43,"wind":3.0,"build":0.56,"pump":0.97,"rain":2.0,"snip":0.27,"pluck":0.38,"basket":0.38}[kind]
	var size = int(rate*seconds)
	var bytes = PackedByteArray()
	bytes.resize(size*2)
	var filtered = 0.0
	for i in size:
		var t = float(i)/rate
		var r = rng.randf_range(-1,1)
		filtered = lerpf(filtered,r,0.07)
		var v = 0.0
		match kind:
			"bird":
				v = sin(TAU*t*(1470+1350*t))*maxf(0,sin(t*32))*0.22
			"basket":
				v = (0.68*sin(TAU*t*133)+0.23*sin(TAU*t*296))*exp(-26*t)+filtered*0.55*exp(-11*t)
			"pump":
				v = sin(t*TAU*94)*0.32+sin(t*TAU*46)*0.22+filtered*0.37
			"rain":
				v = filtered*0.8+r*0.17
			"snip":
				v = (r*0.72+sin(t*TAU*1811)*0.19)*exp(-38*fmod(t,0.159))
			"pluck":
				v = (filtered+sin(t*TAU*(263+110*t))*0.185)*exp(-12*fmod(t,0.197))
			"wind":
				v = filtered*(0.58+0.16*sin(TAU*t/3))
			"water":
				v = 0.44*filtered+0.085*sin(TAU*t*(467+630*t))*sin(t*57)
			"coins":
				for j in 3:
					if t>j*0.09:
						v += sin(t*TAU*[784,988,1175][j])*0.24*exp(-9*(t-j*0.09))
			"step","build":
				v = (filtered+sin(TAU*t*88)*0.24)*exp(-22*fmod(t,0.19))
			"leaves":
				v = r*0.18*absf(sin(23*t))+filtered
				if t>0.24:
					v += sin(TAU*t*175)*0.31*exp(-23*(t-0.24))
		var envelope = minf(1,minf(t*200,(seconds-t)*19))
		bytes.encode_s16(i*2,int(clampf(v*envelope,-1,1)*32000))
	var sample = AudioStreamWAV.new()
	sample.mix_rate = rate
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.data = bytes
	if kind in ["wind","rain"]:
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_end = size
	return sample

func play(kind:String,volume := -7.0):
	if muted or AudioServer.get_driver_name()=="Dummy":
		return
	var p = AudioStreamPlayer.new()
	add_child(p)
	p.volume_db = volume
	p.pitch_scale = rng.randf_range(0.94,1.06)
	p.stream = samples[kind]
	p.finished.connect(p.queue_free)
	p.play()

func tick(t:float,moving:bool,running:bool):
	ambience.stream_paused = muted
	if t > bird_at:
		bird_at = t+rng.randf_range(7,16)
		play("bird",-22)
	if moving and t>foot_at:
		foot_at = t+(0.265 if running else 0.41)
		play("step",-17)

func outdoors(f,distance:float):
	rain.stream_paused = muted or f.weather()!="Mưa"
	if f.d.fair.active and distance<9 and f.d.time>=snip_at and f.d.time-f.d.fair.homes.binh.last<65 and f.d.fair.homes.binh.last>=0:
		snip_at = f.d.time+1.75
		play("snip",-6-distance*2)
