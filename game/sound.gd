extends AudioStreamPlayer

# Short synthesized cues keep the demo independent of audio files.
var enabled = true
var clips = {}
var bgm_cache = {}
var current_theme = ""
var voices = []
var index = 0
var bgm_player = AudioStreamPlayer.new()
const RATE = 22050

func _ready():
	volume_db = -13
	bgm_player.volume_db = -18
	add_child(bgm_player)
	for i in 3:
		var player = AudioStreamPlayer.new()
		add_child(player)
		player.volume_db = volume_db
		voices.append(player)
	clips["pick"] = _make([523],0.07)
	for key in ["step","hoof","swing","bow","charge","hit","fire","water","cannon"]:
		clips[key] = _effect(key)
	clips["heal"] = _make([523,659,784],0.15)
	clips["ploy"] = _make([440,554,659,880],0.09)
	clips["promote"] = _make([392,494,587,784,988],0.13)
	clips["relic"] = _make([659,880,1175],0.11)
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
	var seconds = {"step":0.10,"hoof":0.17,"swing":0.14,"bow":0.24,"charge":0.20,"hit":0.23,"fire":0.34,"water":0.32,"cannon":0.36}[key]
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
			"fire":
				value = (noise*1.45+0.45*sin(TAU*(130+90*u)*t))*pow(sin(PI*u),0.8)*exp(-3.2*t)+0.4*hit*exp(-12*t)
			"water":
				value = (noise*1.15*(0.5+0.5*sin(TAU*9*t))+0.35*sin(TAU*(380-160*u)*t))*pow(sin(PI*u),0.9)*exp(-2.8*t)
			"cannon":
				value = (sin(TAU*68*t+11.0*(1-exp(-45*t)))*1.2+noise*1.35*exp(-8*t))*exp(-5.5*t)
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
	if enabled and key in clips:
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

func _make_bgm(theme: String) -> AudioStreamWAV:
	# Synthesize classic 16-bit East-Asian pentatonic (D minor) strategy loop.
	var step_sec = 0.25 if theme == "camp" else (0.20 if theme == "march" else 0.16)
	var melody = []
	var bass = []
	if theme == "camp":
		melody = [294,0,349,392, 440,0,392,349, 330,0,294,262, 294,0,0,0, 440,0,523,440, 392,0,349,330, 294,330,349,392, 294,0,0,0]
		bass = [147,0,0,0, 110,0,0,0, 131,0,0,0, 147,0,110,0, 175,0,0,0, 196,0,0,0, 147,0,131,0, 147,0,0,0]
	elif theme == "boss":
		melody = [294,294,349,440, 523,440,392,349, 440,440,523,587, 523,440,392,0, 587,523,440,392, 349,392,440,349, 330,294,262,330, 294,0,294,0]
		bass = [147,147,147,110, 131,131,147,147, 175,175,196,196, 147,147,110,110, 175,175,147,147, 131,131,110,110, 131,131,110,131, 147,147,147,0]
	else:
		melody = [294,0,349,440, 440,392,349,294, 392,0,440,523, 440,0,0,0, 587,0,523,440, 392,440,349,330, 294,349,392,330, 294,0,0,0]
		bass = [147,0,110,0, 147,0,110,0, 196,0,147,0, 110,0,147,0, 175,0,147,0, 196,0,131,0, 147,0,110,0, 147,0,110,0]
	var steps = melody.size()
	var step_len = int(step_sec * RATE)
	var total = steps * step_len
	var samples = PackedByteArray()
	samples.resize(total * 2)
	var use_drum = theme != "camp"
	for s in steps:
		var mf = float(melody[s])
		var bf = float(bass[s])
		var drum_hit = use_drum and (s % 4 == 0 or (theme == "boss" and s % 2 == 0))
		for i in step_len:
			var t = float(i) / RATE
			var u = float(i) / step_len
			var v = 0.0
			if mf > 0.0:
				var env = minf(1.0, t * 90.0) * pow(1.0 - u, 1.35)
				var ph = TAU * mf * t
				# Classic flute/square-triangle blend
				v += (0.55 * sin(ph) + 0.20 * sin(ph * 2.0) + 0.10 * sin(ph * 3.0)) * env * 0.42
			if bf > 0.0:
				var benv = minf(1.0, t * 60.0) * pow(1.0 - u, 1.1)
				v += sin(TAU * bf * t) * benv * 0.30
			if drum_hit:
				v += sin(TAU * 82.0 * t + 6.0 * (1.0 - exp(-55.0 * t))) * exp(-28.0 * t) * 0.24
			samples.encode_s16((s * step_len + i) * 2, int(clampf(v, -1.0, 1.0) * 22000))
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_begin = 0
	wave.loop_end = total
	wave.data = samples
	return wave

func play_theme(theme: String):
	current_theme = theme
	if not enabled or theme.is_empty() or DisplayServer.get_name() == "headless":
		bgm_player.stop()
		return
	if not theme in bgm_cache:
		bgm_cache[theme] = _make_bgm(theme)
	play_bgm(bgm_cache[theme])

func resume_bgm():
	if enabled and not current_theme.is_empty():
		play_theme(current_theme)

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
