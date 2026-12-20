extends RefCounted

# The rules resolve once. This view advances independently, including during fast
# playback, so a lethal counter and a victory cannot be drawn ahead of the hit.
var actor
var path = []
var units
var logbook
var fired
var evacuated
var command = ""
var elapsed = 0.0
var walk = 0.0
var duration = 0.0
var exchanges = []
var active = null
var impacts = {}
var cues = []
var cue_index = 0
var step_time = 0.0
var departure = false
var event_label = ""
var element = ""
var just_impacted = []
var field

func _init(b,id):
	actor = id
	field = b.p.field
	units = b.units.duplicate()
	units[id] = units[id].duplicate()
	logbook = b.logbook.slice(-3)
	fired = b.fired.duplicate()
	evacuated = b.evacuated.duplicate()

const CombatRules = preload("res://game/combat_rules.gd")

func resolve(b,route,action,skill_id=""):
	path = route
	command = action
	departure = actor in b.evacuated
	var kind = b.p.class_visual(b.p.kind(actor))
	var step = 0.095 if kind=="horse" else (0.145 if kind=="cart" else 0.125)
	var steps = path.size()-1
	walk = minf(1.5,step*steps)
	if steps:
		step_time = walk/steps
		for i in steps:
			if i%2==0 and i*step_time < 1.46:
				cues.append([i*step_time,"hoof" if kind=="horse" else "step"])
	duration = walk + (0.09 if steps else 0.13)
	if action=="event":
		for event in b.p.battle.events:
			if not event.id in fired and event.id in b.fired:
				event_label = event.label
		cues.append([walk+0.06,"signal"])
		duration = walk+0.56
	var skill_cue = ""
	if action=="skill":
		var sk = CombatRules.skill_def(b.p, actor, skill_id)
		var elem = str(sk.get("element", ""))
		element = elem
		if elem == "fire":
			skill_cue = "fire"
		elif elem == "water":
			skill_cue = "water"
		elif elem == "scout" or int(sk.get("power", 0)) == 0:
			skill_cue = "ploy"
			if element.is_empty():
				element = "ploy"
			cues.append([walk+0.06, "ploy"])
			duration = maxf(duration, walk+0.42)
	if departure:
		duration = maxf(duration,walk+0.42)
	for hit in b.hits:
		# Only copy participants. Other units are immutable until this order ends.
		var id = hit.target
		if id!=actor:
			units[id] = units[id].duplicate()
			units[id].hp = hit.before
		if exchanges.is_empty() or hit.counter:
			var start = walk+0.035 if exchanges.is_empty() else exchanges.back().impact+0.34
			var source = hit.actor
			var from = path.back() if source==actor else units[source].pos
			var to = path.back() if id==actor else units[id].pos
			var style = b.p.class_visual(b.p.kind(source)) if hit.amount<0 else "heal"
			var draw_time = {"bow":0.24,"horse":0.18,"heal":0.22,"cart":0.24}.get(style,0.16)
			var flight = clampf(Vector2(from).distance_to(Vector2(to))*0.102,0.20,0.42) if style in ["bow","cart"] else (0.17 if style=="heal" else 0.105)
			var release = start+draw_time
			var impact = release+flight
			var ex = {"actor":source,"from":from,"to":to,"style":style,"start":start,
				"release":release,"impact":impact,"counter":hit.counter,"hits":[]}
			exchanges.append(ex)
			var cue_name = skill_cue if (action=="skill" and not skill_cue.is_empty() and not hit.counter) else {"bow":"bow","horse":"charge","heal":"heal","cart":"cannon"}.get(style,"swing")
			cues.append([release,cue_name])
			if style!="heal":
				cues.append([impact,"hit"])
			duration = impact+0.52
		exchanges.back().hits.append(hit)
	if not exchanges.is_empty():
		active = exchanges.front()

func advance(seconds):
	just_impacted.clear()
	elapsed = minf(elapsed+seconds,duration)
	if elapsed>=walk and actor in units:
		units[actor].pos = path.back()
	for ex in exchanges:
		if elapsed<ex.start:
			break
		active = ex
		if elapsed>=ex.impact:
			for hit in ex.hits:
				if not hit.target in impacts:
					if hit.has("message"):
						logbook.append(hit.message)
						if logbook.size()>3:
							logbook.pop_front()
					units[hit.target].hp = hit.hp
					impacts[hit.target] = {"hit":hit,"time":ex.impact,"from":ex.from,"pos":units[hit.target].pos,"style":ex.style,"element":element}
					just_impacted.append({"hit":hit,"style":ex.style,"element":element})
				if hit.hp==0 and elapsed>=ex.impact+0.33:
					units.erase(hit.target)
	var cue = ""
	while cue_index<cues.size() and elapsed>=cues[cue_index][0]:
		cue = cues[cue_index][1]
		cue_index+=1
	return cue

func walking():
	return elapsed<walk

func moving_step():
	return mini(int(elapsed/step_time),path.size()-2) if walking() else 0

func moving_position():
	if not walking():
		return Vector2(path.back())
	var i = moving_step()
	var t = elapsed/step_time-i
	# Slight easing at departure and arrival without stopping at intermediate cells.
	if i==0:
		t *= 1.0-0.45*(1.0-t)*(1.0-t)
	if i==path.size()-2:
		t += t*t*(1.0-t)*0.45
	return Vector2(path[i]).lerp(Vector2(path[i+1]),t)

func moving_direction():
	var i = moving_step()
	return path[i+1]-path[i] if walking() else Vector2i.ZERO

func focus():
	if active!=null and elapsed>=active.start and active.actor in units:
		return active.actor
	return actor

# All distances here are in board cells, independent of the window/board size.
func pose(id):
	var frame = {"key":"idle","offset":Vector2.ZERO,"dir":Vector2.ZERO,"alpha":1.0,
		"color":Color.WHITE,"arm":false,"wind":0.0,"power":0.0}
	if actor==id and walking():
		var beat = elapsed/step_time
		frame.dir = Vector2(moving_direction())
		frame.key = "stride" if int(beat*2)%2==0 else "push"
		frame.offset.y = -0.043*absf(sin(beat*PI))
		return frame
	if actor==id and departure:
		frame.alpha = clampf(1.0-(elapsed-walk)/0.38,0,1)
	var ex = active
	if ex!=null and ex.actor==id and elapsed>=ex.start:
		var t = elapsed-ex.impact
		frame.dir = (field.top(ex.to)-field.top(ex.from)).normalized()
		var wind = smoothstep(ex.start,ex.release,elapsed)
		var release = smoothstep(ex.release,ex.impact,elapsed)
		var reset = 1.0-smoothstep(0.055,0.27,t)
		frame.wind = wind*reset
		frame.power = release*reset
		frame.arm = t<0.27
		if frame.arm:
			frame.key = "ready" if elapsed<ex.release else "strike"
			match ex.style:
				"bow":
					frame.offset = frame.dir*(0.025*wind-0.07*release)*reset
				"heal":
					frame.key = "cast"
					frame.offset.y = -0.055*wind*reset
				_:
					var advance = 0.36 if ex.style=="horse" else 0.235
					frame.offset = frame.dir*lerpf(-0.095*wind,advance,release)*reset
					frame.offset.y -= 0.05*sin(PI*release)
	if id in impacts:
		var event = impacts[id]
		var age = elapsed-event.time
		if event.hit.amount<0:
			if not frame.arm:
				frame.dir = (field.top(event.from)-field.top(event.pos)).normalized()
			if age<0.255:
				frame.key = "hurt"
				var shove = smoothstep(0,0.045,age)*(1-smoothstep(0.05,0.23,age))
				frame.offset = -frame.dir*0.14*shove
				frame.offset.y -= sin(PI*clampf(age/0.23,0,1))*0.06
				frame.color = Color(1.8,0.67,0.48).lerp(Color.WHITE,clampf(age/0.18,0,1))
			if event.hit.hp==0:
				frame.alpha = 1.0-smoothstep(0.10,0.33,age)
				frame.offset.y += (1-frame.alpha)*0.14
		else:
			frame.color = Color(1.15,1.7,1.35).lerp(Color.WHITE,clampf(age/0.26,0,1))
	return frame
