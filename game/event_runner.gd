extends RefCounted

# Event trigger runner for interact, adjacent debate/duel, turnStart, and hpBelow.
const Pack = preload("res://game/pack.gd")
const Pathfinder = preload("res://game/pathfinder.gd")

static func interact_event_at(b, id: String, dest: Vector2i) -> Dictionary:
	if b.p.kind(id) == "cart":
		return {}
	for e in b.p.battle.events:
		var trig = str(e.get("trigger", "interact"))
		if trig == "interact" and Pack.coord(e.at) == dest and e.id not in b.fired and b.turn <= int(e.throughRound):
			return e
	return {}

static func check_turn_events(b):
	for e in b.p.battle.events:
		if e.id in b.fired:
			continue
		if str(e.get("trigger", "")) == "turnStart" and int(e.get("round", 0)) == b.turn:
			_run_event(b, e)

static func check_post_action_events(b, actor_id: String):
	if not b.state.active_interaction.is_empty():
		return
	for e in b.p.battle.events:
		if e.id in b.fired:
			continue
		var trig = str(e.get("trigger", ""))
		if trig == "adjacent":
			var a = str(e.get("actorA", ""))
			var other = str(e.get("actorB", ""))
			if (actor_id == a or actor_id == other) and a in b.units and other in b.units:
				if Pathfinder.distance(b.units[a].pos, b.units[other].pos) == 1:
					_run_event(b, e)
					return
		elif trig == "hpBelow":
			var who = str(e.get("actor", ""))
			var ratio = int(e.get("ratio", 50))
			if who in b.units and b.units[who].hp * 100 <= int(b.p.stats(who).hp) * ratio:
				_run_event(b, e)
				return

static func _run_event(b, e: Dictionary):
	if bool(e.get("once", true)):
		b.fired.append(e.id)
	if e.has("label"):
		b.note("이벤트 · " + str(e.label))
	for f in e.get("effects", []):
		apply_effect(b, f)

static func apply_effect(b, f: Dictionary):
	var op = str(f.get("op", ""))
	match op:
		"setFlag":
			b.flags[f.key] = bool(f.value)
			b.p.campaign.flags[f.key] = bool(f.value)
		"reinforce":
			b.pending.append(f)
		"shiftAlignment":
			var delta = int(f.get("delta", 0))
			b.p.campaign.shift_alignment(delta)
			b.note("성향 변화 %+d (%s)" % [delta, b.p.campaign.alignment_label()])
		"applyStatus":
			var target = str(f.get("actor", ""))
			if target in b.units:
				b.apply_status(target, str(f.get("status", "confused")), int(f.get("turns", 2)))
		"grantItem":
			var item_id = str(f.get("item", ""))
			b.p.campaign.grant_item(item_id)
			var item_name = str(b.p.item_table().get(item_id, {}).get("name", item_id))
			b.note("보물 획득 · " + item_name)
		"retreat":
			var target = str(f.get("actor", ""))
			if target in b.units:
				b.units.erase(target)
				b.note(b.name_of(target) + " 전장 이탈")
		"weather":
			b.state.weather = str(f.get("value", "sunny"))
			b.note("날씨 변화 · " + b.state.weather_name())
		"debate":
			var did = str(f.get("id", ""))
			var debates = b.p.battle.get("debates", {})
			if did in debates:
				var payload = debates[did].duplicate(true)
				payload["kind"] = "debate"
				payload["id"] = did
				b.state.active_interaction = payload
		"duel":
			var did = str(f.get("id", ""))
			var duels = b.p.battle.get("duels", {})
			if did in duels:
				var payload = duels[did].duplicate(true)
				payload["kind"] = "duel"
				payload["id"] = did
				b.state.active_interaction = payload

static func resolve_interaction(b, choice_idx: int) -> Dictionary:
	var inter = b.state.active_interaction
	if inter.is_empty():
		return {}
	var choices = inter.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {}
	var picked = choices[choice_idx]
	b.state.active_interaction = {}
	if picked.has("cutin"):
		var c = picked.cutin
		b.state.queue_cutin(str(c.get("actor", "")), str(c.get("tag", "smug")), str(c.get("line", "")))
	if picked.has("note"):
		b.note(str(picked.note))
	for eff in picked.get("effects", []):
		apply_effect(b, eff)
	b._check()
	return picked
