extends AudioStreamPlayer

# Short synthesized cues keep the demo independent of audio files.
var enabled = true
var clips = {}
var voices = []
var index = 0
var bgm_player = AudioStreamPlayer.new()
const RATE = 22050

func _ready():
	volume_db = -13
	bgm_player.volume_db = -15
	add_child(bgm_player)
	for i in 3:
		var player = AudioStreamPlayer.new()
		add_child(player)
		player.volume_db = volume_db
		voices.append(player)
	clips["pick"] = _make([523],0.07)
	for key in ["step","hoof","swing","bow","charge","hit"]:
		clips[key] = _effect(key)
	clips["heal"] = _make([523,659,784],0.15)
	clips["signal"] = _make([294,440,587],0.2)
	clips["enemy"] = _make([146,98],0.15,true)
	clips["ally"] = _make([392,523],0.15)
	clips["win"] = _make([294,370,440,587,740,880],0.18)
	clips["lose"] = _make([294,220,165,147],0.25)

# Seeded, precomputed envelopes. Replaying a hit never synthesizes audio on
# the animation frame. The short release and the impact can overlap.
func _effect(key):
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	var seconds = {"step":0.10,"hoof":0.17,"swing":0.14,"bow":0.24,"charge":0.20,"hit":0.23}[key]
	var length = int(seconds*RATE)
	var samples = PackedByteArray()
	samples.resize(length*2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 164
	var noise = 0.0
	for i in length:
		var t = float(i)/RATE
		var u = float(i)/length
		var air = rng.randf_range(-1,1)
		noise = lerpf(noise,air,0.24)
		var hit = sin(TAU*95*t+7.5*(1-exp(-104*t)))
		var value = 0.0
		match key:
			"step":
				value = (hit*0.35+noise*0.55)*exp(-42*t)
			"hoof":
				var beat = fposmod(t,0.082)
				value = (sin(TAU*142*beat+5.3*(1-exp(-180*beat)))+air*0.32)*exp(-52*beat)
				value *= 0.63 if t>0.082 else 0.82
			"swing","charge":
				value = noise*1.55*pow(sin(PI*u),1.7)
				if key=="charge":
					value += 0.50*hit*(1-u)
			"bow":
				value = 0.56*sin(TAU*(620-800*t)*t)*exp(-21*t)+noise*exp(-15*t)
				value += 0.2*sin(TAU*1040*t)*exp(-40*t)
			"hit":
				value = (hit+noise*1.35)*exp(-21*t)+0.54*air*exp(-72*t)
				value += 0.25*sin(TAU*1570*t)*exp(-26*t)
		var envelope = minf(1.0,t*850)*minf(1.0,(1.0-u)*12)
		samples.encode_s16(i*2,int(clampf(envelope*value,-1,1)*26800))
	wave.data = samples
	return wave

func _make(notes, seconds, drum=false):
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	var samples = PackedByteArray()
	var length = int(seconds*RATE)
	samples.resize(2*length*notes.size())
	for j in notes.size():
		for i in length:
			var t = float(i)/RATE
			var envelope = minf(1,t*350)*pow(1.0-float(i)/length,2)
			var phase = TAU*notes[j]*t
			if drum:
				phase += 8*(1-exp(-40*t))
			var value = (sin(phase)+0.25*sin(phase*2.01)+0.12*sin(phase*3.02))*envelope
			samples.encode_s16((j*length+i)*2,int(value*21000))
	wave.data = samples
	return wave

func cue(key):
	if enabled:
		if key in ["win","lose","ally","enemy"]:
			silence()
			stream = clips[key]
			play()
		else:
			var player = voices[index]
			index = (index+1)%voices.size()
			player.stream = clips[key]
			player.play()

func silence():
	stop()
	for voice in voices:
		voice.stop()

func play_bgm(stream: AudioStream):
	if not enabled or stream == null:
		bgm_player.stop()
		return
	if bgm_player.stream == stream and bgm_player.playing:
		return
	bgm_player.stream = stream
	bgm_player.play()

func stop_bgm():
	bgm_player.stop()
