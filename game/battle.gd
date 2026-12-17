extends RefCounted

# Facade over modular battle core: BattleState, Pathfinder (ZoC), CombatRules, EnemyAI, EventRunner.
const Pack = preload("res://game/pack.gd")
const BattleState = preload("res://game/battle_state.gd")
const Pathfinder = preload("res://game/pathfinder.gd")
const CombatRules = preload("res://game/combat_rules.gd")
const EnemyAI = preload("res://game/enemy_ai.gd")
const EventRunner = preload("res://game/event_runner.gd")

const DIRS = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const SKILLS = {"spear": ["군기 고무", 2, 7], "bow": ["연사", 3, -7], "horse": ["돌파", 1, -13], "medic": ["회춘", 3, 12]}

var p
var state = BattleState.new()
var pathfinder = Pathfinder.new()
var units = {}
var turn = 1
var phase = "ally"
var outcome = ""
var flags = {}
var fired = []
var pending = []
var queue = []
var logbook = []
var history = []
var stores = []
var evacuated = []
var potions = 0
var techniques = []
# Resolved hits are presentation events. History stays a list of commands.
var hits = []

func _init(pack):
	p = pack
	var base_seed = int(p.battle.get("seed", p.digest.hash() ^ p.battle.id.hash()))
	state.init_rng(base_seed)
	state.weather = state.weather_for_turn(p.battle, 1)
	flags = p.loadout.flags.duplicate()
	stores = p.battle.win.get("stores", []).duplicate()
	potions = 1 if flags.get("both_stores", false) else 0
	for id in p.battle.allies:
		_spawn(id, p.battle.allies[id], "")
	for e in p.battle.enemies:
		_spawn(e.actor, e.at, e.ai)
	note("제1턴  ·  아군의 차례")
	if p.is_v2():
		EventRunner.check_turn_events(self)

func to_dict() -> Dictionary:
	return state.to_dict(self)

func from_dict(d: Dictionary) -> bool:
	return state.from_dict(self, d)

func zoc_tiles(enemy_faction: bool) -> Dictionary:
	if not p.rules().get("zoc", false):
		return {}
	return Pathfinder.faction_zoc_tiles(p, units, enemy_faction)

func next_pack():
	if outcome != "win" or p.battle.get("next") == null:
		return null
	var next_state = p.loadout.duplicate(true)
	next_state.flags = flags.duplicate()
	next_state.order = []
	if p.is_v2():
		p.campaign.flags = flags.duplicate(true)
		next_state["campaign"] = p.campaign.to_dict()
	for entry in p.data.battles:
		if entry.id == p.battle.next:
			for table in [next_state.gear, next_state.jobs]:
				for id in table.keys():
					if not id in entry.allies or p.kind(id) == "cart" or entry.get("level", 1) < 2 or (entry.get("level", 1) < 3 and (table == next_state.jobs or table[id] == "seal")):
						table.erase(id)
	return p.instance(p.battle.next, next_state)

func skill_targets(id, dest, skill_id = ""):
	var result = []
	if p.is_v2():
		var sk = CombatRules.skill_def(p, id, skill_id)
		if sk.is_empty():
			return result
		if int(units[id].get("mp", 0)) < int(sk.get("mp", 0)):
			return result
		if str(sk.get("element", "")) == "fire" and state.weather == "rain":
			return result
		var r = sk.get("range", [1, 2])
		var power = int(sk.get("power", 0))
		for other in units:
			var u = units[other]
			if id != other and not p.field.in_range(dest, u.pos, [1, r[1]], false):
				continue
			if power < 0 and u.ai != "" or power > 0 and u.ai == "" and p.kind(other) != "cart" and u.hp < p.stats(other).hp:
				result.append(other)
			elif power == 0 and u.ai != "" and not str(sk.get("status", "")).is_empty():
				result.append(other)
		return result
	if p.level < 2 or id in techniques or not p.kind(id) in SKILLS:
		return result
	var skill = SKILLS[p.kind(id)]
	for other in units:
		var u = units[other]
		if id != other and not p.field.in_range(dest, u.pos, [1, skill[1]], false):
			continue
		if skill[2] < 0 and u.ai != "" or skill[2] > 0 and u.ai == "" and p.kind(other) != "cart" and u.hp < p.stats(other).hp:
			result.append(other)
	return result

func can_drink(id):
	return potions > 0 and p.kind(id) != "cart" and units[id].hp < p.stats(id).hp

func _spawn(id, at, ai):
	var s = p.stats(id)
	var u = {"pos": Pack.coord(at), "hp": int(s.hp), "ai": ai, "used": false, "heals": 3}
	if p.is_v2():
		u["mp"] = int(s.get("mp", 16))
		u["statuses"] = {}
	units[id] = u

func apply_status(id: String, status_name: String, turns: int):
	if not id in units:
		return
	if not units[id].has("statuses"):
		units[id]["statuses"] = {}
	units[id].statuses[status_name] = maxi(turns, int(units[id].statuses.get(status_name, 0)))
	var names = {"confused": "혼란", "rooted": "이동불가", "paralyzed": "마비", "taunted": "도발", "atk_up": "공격상승", "def_up": "방어상승", "atk_down": "공격저하", "def_down": "방어저하", "move_up": "신속"}
	note("%s · %s (%d턴)" % [name_of(id), names.get(status_name, status_name), turns])

func _tick_statuses(for_enemy: bool):
	if not p.is_v2():
		return
	for id in units.keys():
		if not id in units:
			continue
		var u = units[id]
		if (u.ai != "") != for_enemy:
			continue
		if u.has("statuses"):
			for st in u.statuses.keys():
				u.statuses[st] = int(u.statuses[st]) - 1
				if u.statuses[st] <= 0:
					u.statuses.erase(st)
		var eff = state.tile_effect_at(u.pos)
		if eff.get("type", "") == "burning":
			var burn = mini(3, u.hp - 1)
			if burn > 0:
				u.hp -= burn
				note("%s 화상 −%d" % [name_of(id), burn])
		var heal_pct = p.terrain_heal_pct(u.pos)
		if heal_pct > 0 and p.kind(id) != "cart":
			var max_hp = int(p.stats(id).hp)
			if u.hp < max_hp:
				var gain = maxi(1, int(round(max_hp * float(heal_pct) / 100.0)))
				var actual = mini(gain, max_hp - u.hp)
				u.hp += actual
				note("%s %s 회복 +%d" % [name_of(id), p.terrain(u.pos).name, actual])

func name_of(id):
	return p.data.actors[id].name

func note(s):
	logbook.append(s)
	if logbook.size() > 20:
		logbook.pop_front()

func occupant(v):
	for id in units:
		if units[id].pos == v:
			return id
	return ""

func available(id):
	if outcome != "" or phase != "ally" or not units.has(id) or units[id].ai != "" or units[id].used:
		return false
	var st = units[id].get("statuses", {})
	if st.has("confused") or st.has("paralyzed"):
		return false
	return true

func remaining():
	return units.keys().filter(available)

func _order(v):
	return v.y * 26 + v.x

func paths(id, budget = -1):
	return pathfinder.paths(p, units, id, budget, state.weather)

static func route(prev, dest):
	return Pathfinder.route(prev, dest)

static func distance(a, b):
	return Pathfinder.distance(a, b)

func reaches(id, a, b):
	return p.field.in_range(a, b, p.stats(id).range)

func damage(id, target, tile, counter = false, source = null):
	return CombatRules.damage(p, units, id, target, tile, counter, source, state.weather)

func forecast(id, dest, target):
	var det = CombatRules.forecast_detail(p, units, id, dest, target, state.weather)
	return [det.damage, det.counter]

func forecast_detail(id, dest, target) -> Dictionary:
	return CombatRules.forecast_detail(p, units, id, dest, target, state.weather)

func targets(id, dest):
	var result = {}
	for other in units:
		var u = units[other]
		if u.ai != "" and reaches(id, dest, u.pos):
			result[other] = "attack"
		if u.ai == "" and "heal" in p.stats(id).get("skills", []) and units[id].heals > 0 and p.kind(other) != "cart" and u.hp < p.stats(other).hp and (id == other or p.field.in_range(dest, u.pos, [1, 2], false)):
			result[other] = "heal"
	return result

# A quick order is a suggestion only. act() still validates the exact tile
# and target the player confirms, including after cancelling the suggestion.
func approaches(id, area):
	var result = {}
	var stats = p.stats(id)
	var healer = "heal" in stats.get("skills", []) and units[id].heals > 0
	for other in units:
		var u = units[other]
		var aid = u.ai == ""
		if aid and (not healer or id == other or p.kind(other) == "cart" or u.hp >= p.stats(other).hp):
			continue
		if not aid and stats.range == null:
			continue
		var best = []
		var radius = [1, 2] if aid else stats.range
		for tile in ring(u.pos, radius, not aid):
			if not tile in area.costs or not p.field.in_range(tile, u.pos, radius, not aid):
				continue
			var back = 0 if aid else forecast(id, tile, other)[1]
			var rank = [int(back >= units[id].hp), int(back > 0), area.costs[tile], back, -p.terrain(tile).def, _order(tile)]
			if _better(rank, best):
				best = rank
				result[other] = {"dest": tile, "action": "heal" if aid else "attack"}
	return result

func threat_for(id):
	var result = {}
	var radius = p.stats(id).range
	if radius != null:
		for v in paths(id, 0 if units[id].ai == "hold" else -1).costs:
			for tile in ring(v, radius, true):
				if not tile in result and p.terrain(tile).cost != null and p.field.in_range(v, tile, radius):
					result[tile] = true
	return result

# Highlight only the selected destination's actual range. Cells in the range
# ring that are obstructed stay distinct from cells that are simply too far.
func attack_area(id, source, technique = false, skill_id = ""):
	var area = {"open": {}, "blocked": {}, "obstacles": {}}
	var r = p.stats(id).range
	if technique:
		if p.is_v2():
			var sk = CombatRules.skill_def(p, id, skill_id)
			r = sk.get("range", null) if not sk.is_empty() else null
		else:
			var skill = SKILLS[p.kind(id)]
			r = [0 if skill[2] > 0 else 1, skill[1]]
	if r == null:
		return area
	var height = p.field.height(source)
	for v in ring(source, r, not technique):
		if p.terrain(v).cost == null:
			continue
		if p.field.in_range(source, v, r, not technique):
			area.open[v] = true
		elif distance(source, v) <= r[1] or height > p.field.height(v):
			area.blocked[v] = "절벽" if r[1] == 1 else "시야 차단"
			area.obstacles[v] = v if r[1] == 1 else p.field.first_blocker(source, v)
	return area

func event_at(id, dest):
	return EventRunner.interact_event_at(self, id, dest)

func _change_hp(id, target, amount, counter = false):
	var before = units[target].hp
	var after = clampi(before + amount, 0, p.stats(target).hp)
	units[target].hp = after
	hits.append({"actor": id, "target": target, "before": before, "hp": after,
		"amount": amount if amount < 0 else after - before, "counter": counter})

func _strike(id, target, amount, counter):
	_change_hp(id, target, -amount, counter)
	var message = "%s%s → %s   −%d" % [name_of(id), " 반격" if counter else "", name_of(target), amount]
	hits.back().message = message
	note(message)
	if units[target].hp <= 0:
		units.erase(target)
		note(name_of(target) + " 철수")

func _fight(id, target):
	CombatRules.resolve_combat(self, id, target)

func _check():
	for id in p.battle.loseOnDeath:
		if not units.has(id):
			outcome = name_of(id) + " 부대가 쓰러졌습니다."
			return
	var w = p.battle.win
	if not units.has(w.actor):
		outcome = "호송에 실패했습니다."
	elif w.get("type") == "defend":
		if stores.is_empty():
			outcome = "두 창고를 모두 잃었습니다."
	elif w.get("type") == "rout":
		var enemies_left = units.values().any(func(u): return u.ai != "")
		if not enemies_left and pending.is_empty():
			outcome = "win"
	elif w.get("type") == "choice" and evacuated.size() == w.rescue.size():
		flags.escaped = true
		outcome = "win"
	elif units[w.actor].pos == Pack.coord(w.at):
		outcome = "win"

func act(id, dest, action, target = ""):
	if not available(id) or not paths(id).costs.has(dest):
		return false
	var e = event_at(id, dest)
	match action:
		"skill":
			if skill_targets(id, dest, target).is_empty():
				return false
		"potion":
			if not can_drink(id):
				return false
		"attack", "heal":
			if targets(id, dest).get(target) != action:
				return false
		"event":
			if e.is_empty():
				return false
		"wait":
			pass
		_:
			return false
	if p.is_v2():
		state.push_undo(self)
	hits = []
	history.append([id, Pack.label(dest), action, target])
	units[id].pos = dest
	units[id].used = true
	match action:
		"skill":
			if p.is_v2():
				CombatRules.cast_v2_skill(self, id, dest, target, "")
			else:
				var skill = SKILLS[p.kind(id)]
				note(name_of(id) + " · " + skill[0])
				for other in skill_targets(id, dest):
					if skill[2] < 0:
						_strike(id, other, -skill[2], false)
					else:
						_change_hp(id, other, skill[2])
				techniques.append(id)
		"potion":
			potions -= 1
			_change_hp(id, id, 10)
			note(name_of(id) + " · 회복약 사용")
		"attack":
			_fight(id, target)
		"heal":
			var n = mini(10, int(p.stats(target).hp) - units[target].hp)
			_change_hp(id, target, n)
			units[id].heals -= 1
			note("%s 치료 → %s   +%d" % [name_of(id), name_of(target), n])
			if p.is_v2() and p.kind(id) != "cart":
				var res = p.campaign.grant_exp(p.data, id, 20)
				if res.leveled_up:
					p.refresh_stats()
					note("%s 레벨 업! Lv.%d" % [name_of(id), res.level])
		"event":
			fired.append(e.id)
			note(name_of(id) + " · " + e.label)
			for f in e.effects:
				EventRunner.apply_effect(self, f)
		"wait":
			note(name_of(id) + "  ·  " + Pack.label(dest) + " 대기")
	var w = p.battle.win
	if w.get("type") == "choice" and id in w.rescue and id in units and dest == Pack.coord(w.exit):
		evacuated.append(id)
		units.erase(id)
		note(name_of(id) + " 탈출")
	if p.is_v2() and outcome == "":
		EventRunner.check_post_action_events(self, id)
	_check()
	return true

func resolve_interaction(choice_idx: int) -> Dictionary:
	return EventRunner.resolve_interaction(self, choice_idx)

func undo_snapshot() -> bool:
	return state.pop_undo(self)

func end_turn():
	if outcome != "" or phase != "ally":
		return false
	state.undo_snapshots.clear()
	history.append(["end"])
	phase = "enemy"
	note("제%d턴  ·  적군의 차례" % turn)
	_tick_statuses(true)
	for wave in p.battle.get("waves", []):
		if wave.round == turn:
			pending.append(wave)
	for f in pending.duplicate():
		for at in [f.at] + f.get("fallback", []):
			if occupant(Pack.coord(at)) == "":
				_spawn(f.actor, at, f.ai)
				pending.erase(f)
				note("%s  ·  %s 증원 도착" % [name_of(f.actor), at])
				break
	queue = units.keys().filter(func(id): return units[id].ai != "")
	return true

func _better(a, b):
	if b.is_empty():
		return true
	for i in a.size():
		if a[i] != b[i]:
			return a[i] < b[i]
	return false

func plan(id):
	return EnemyAI.plan(self, id)

func ring(center, radius, allow_height = false):
	var tiles = []
	var span = int(radius[1]) + int(allow_height and p.field.max_height > 0 and radius[1] > 1)
	for y in range(maxi(0, center.y - span), mini(p.size.y, center.y + span + 1)):
		var dy = absi(y - center.y)
		var width = span - dy
		for x in range(maxi(0, center.x - width), mini(p.size.x, center.x + width + 1)):
			if absi(x - center.x) + dy >= radius[0] and p.inside(Vector2i(x, y)):
				tiles.append(Vector2i(x, y))
	return tiles

func enemy_step():
	if phase != "enemy" or outcome != "":
		return
	hits = []
	if not queue.is_empty():
		var id = queue.pop_front()
		if not id in units:
			return [Vector2i.ZERO, "", []]
		var move = plan(id)
		units[id].pos = move[0]
		if move[1].begins_with("heal:"):
			var ally_target = move[1].trim_prefix("heal:")
			if ally_target in units:
				var n = mini(10, int(p.stats(ally_target).hp) - units[ally_target].hp)
				_change_hp(id, ally_target, n)
				units[id].heals -= 1
				note("%s 치료 → %s   +%d" % [name_of(id), name_of(ally_target), n])
		elif move[1] != "":
			_fight(id, move[1])
		else:
			note(name_of(id) + " · " + Pack.label(move[0]) + " 대기")
		if p.is_v2() and outcome == "":
			EventRunner.check_post_action_events(self, id)
		_check()
		return move
	if p.battle.win.get("type") == "defend":
		for at in stores.duplicate():
			var there = occupant(Pack.coord(at))
			if there != "" and units[there].ai != "":
				stores.erase(at)
				note(at + " 창고 소실")
		_check()
		if outcome != "":
			return
		var cleared = not units.values().any(func(u): return u.ai != "") and pending.is_empty() and not p.battle.get("waves", []).any(func(w): return w.round > turn)
		if turn >= p.battle.limit or cleared:
			flags.both_stores = stores.size() == 2
			outcome = "win"
			return
	if turn >= p.battle.limit:
		outcome = "제한 턴 안에 도착하지 못했습니다."
		return
	phase = "ally"
	turn += 1
	if p.is_v2():
		state.weather = state.weather_for_turn(p.battle, turn)
		state.tick_tile_effects()
		_tick_statuses(false)
	for u in units.values():
		u.used = false
	note("제%d턴  ·  아군의 차례" % turn)
	if p.is_v2():
		EventRunner.check_turn_events(self)

func outro():
	for o in p.battle.outros:
		if not o.has("ifFlag") or flags.get(o.ifFlag, false):
			return o.lines
	return []

func restore(commands, expected = ""):
	if not commands is Array or commands.size() > 50000:
		return false
	for cmd in commands:
		if not cmd is Array:
			return false
		if cmd == ["end"]:
			if not end_turn():
				return false
			while phase == "enemy" and outcome == "":
				enemy_step()
		elif cmd.size() != 4 or not cmd.all(func(part): return part is String) or not act(cmd[0], Pack.coord(cmd[1]), cmd[2], cmd[3]):
			return false
	return outcome == expected and expected in ["", "win"]
