extends RefCounted

# Hook-based combat, skill, weather, status, and EXP resolution for v1 & v2 packs.
const Pack = preload("res://game/pack.gd")
const Pathfinder = preload("res://game/pathfinder.gd")

const LEGACY_SKILLS = {
	"spear": ["군기 고무", 2, 7],
	"bow": ["연사", 3, -7],
	"horse": ["돌파", 1, -13],
	"medic": ["회춘", 3, 12]
}

static func damage(p, units: Dictionary, id: String, target: String, tile: Vector2i, counter: bool = false, source = null, weather: String = "sunny") -> int:
	var from: Vector2i = units[id].pos if source == null else source
	var s_atk = p.stats(id)
	var s_def = p.stats(target)
	var atk: float = float(s_atk.atk + p.terrain_attack(id, from))
	if s_atk.get("beats") == p.kind(target):
		atk += 3.0
	if p.field.max_height:
		atk += float(p.field.height_bonus(from, tile))
	if p.is_v2():
		var st_a = units[id].get("statuses", {})
		var st_b = units[target].get("statuses", {})
		if st_a.has("atk_up"):
			atk += 3.0
		if st_a.has("atk_down"):
			atk -= 3.0
		if st_a.has("taunted"):
			atk += 2.0
		var aff = p.terrain_affinity(id, from)
		var wb_a = p.weather_bonus(id, weather)
		var wb_b = p.weather_bonus(target, weather)
		atk *= aff * (1.0 + float(wb_a.get("atkPct", 0)) / 100.0)
		var def_val: float = float(s_def.def + p.terrain(tile).def)
		if st_b.has("def_up"):
			def_val += 3.0
		if st_b.has("def_down") or st_b.has("taunted"):
			def_val -= 2.0
		var def_pct = p.terrain_def_pct(target, tile) + int(wb_b.get("defPct", 0))
		if def_pct != 0:
			def_val *= maxf(0.2, 1.0 + float(def_pct) / 100.0)
		if p.has_effect(id, "armor_pierce"):
			def_val *= 0.65
		if weather == "rain" and p.class_group(p.kind(id)) == "archer" and not wb_a.has("atkPct"):
			atk -= 1.0
		var mult = p.matchup_multiplier(id, target)
		var raw = (atk - def_val) * mult
		return maxi(1, int(round(raw * (0.5 if counter else 1.0))))
	var n = int(atk) - int(s_def.def) - int(p.terrain(tile).def)
	return maxi(1, int(n * (0.5 if counter else 1.0)))

static func hit_chance(p, units: Dictionary, id: String, target: String, tile: Vector2i, _source: Vector2i) -> int:
	var rules = p.rules()
	if not rules.get("rng_combat", false):
		return 100
	if p.has_effect(id, "sure_hit") or units[target].get("statuses", {}).has("confused"):
		return 100
	var agi_a = int(p.stats(id).get("agi", 10))
	var agi_b = int(p.stats(target).get("agi", 10))
	var evade = int(p.terrain(tile).def) * 3
	return clampi(90 + (agi_a - agi_b) * 2 - evade, 45, 100)

static func crit_chance(p, units: Dictionary, id: String, target: String, tile: Vector2i, source: Vector2i) -> int:
	var rules = p.rules()
	if not rules.get("rng_combat", false):
		return 0
	if p.has_effect(id, "always_crit"):
		return 100
	var luk_a = int(p.stats(id).get("luk", 10))
	var luk_b = int(p.stats(target).get("luk", 10))
	var bonus = 8 if p.field.height(source) > p.field.height(tile) else 0
	if p.has_effect(id, "high_crit") and p.field.height(source) > p.field.height(tile):
		bonus += 25
	# Forest ambush crit bonus
	if p.is_v2() and p.battle.map[source.y][source.x] == "T":
		bonus += 12
	if units[target].get("statuses", {}).has("confused"):
		bonus += 20
	return clampi(8 + (luk_a - luk_b) * 2 + bonus, 0, 95)

static func double_chance(p, _units: Dictionary, id: String, target: String) -> int:
	var rules = p.rules()
	if not rules.get("rng_combat", false):
		return 0
	var agi_a = int(p.stats(id).get("agi", 10))
	var agi_b = int(p.stats(target).get("agi", 10))
	var bonus = 40 if p.has_effect(id, "double_attack") else 0
	return clampi(maxi(0, (agi_a - agi_b) * 3) + bonus, 0, 75)

static func can_counter(p, units: Dictionary, attacker: String, defender: String, atk_pos: Vector2i, def_pos: Vector2i) -> bool:
	if p.has_effect(attacker, "no_counter"):
		return false
	var st = units[defender].get("statuses", {})
	if st.has("confused") or st.has("paralyzed"):
		return false
	var pat = str(p.class_info(p.kind(defender)).get("pattern", "diamond"))
	return p.field.in_range(def_pos, atk_pos, p.stats(defender).range, true, pat)

static func forecast_detail(p, units: Dictionary, id: String, dest: Vector2i, target: String, weather: String = "sunny") -> Dictionary:
	var t = units[target]
	var hit_dmg = damage(p, units, id, target, t.pos, false, dest, weather)
	var hit_pct = hit_chance(p, units, id, target, t.pos, dest)
	var crit_pct = crit_chance(p, units, id, target, t.pos, dest)
	var dbl_pct = double_chance(p, units, id, target)
	var first_strike = p.is_v2() and p.has_effect(target, "first_strike") and can_counter(p, units, id, target, dest, t.pos)
	var counter_ok = can_counter(p, units, id, target, dest, t.pos) and (first_strike or hit_dmg < t.hp)
	var back_dmg = damage(p, units, target, id, dest, not first_strike, t.pos, weather) if counter_ok else 0
	var back_hit_pct = hit_chance(p, units, target, id, dest, t.pos) if counter_ok else 0
	var hooks = []
	if first_strike:
		hooks.append("선제반격")
	if p.has_effect(id, "no_counter"):
		hooks.append("반격봉쇄")
	if p.has_effect(id, "armor_pierce"):
		hooks.append("방어관통")
	if p.has_effect(id, "always_crit"):
		hooks.append("필살")
	if p.has_effect(id, "double_attack"):
		hooks.append("연격")
	if p.has_effect(target, "mp_shield") and int(t.get("mp", 0)) > 0:
		hooks.append("MP방어")
	if bool(p.class_info(p.kind(id)).get("splash", false)):
		hooks.append("범위포격")
	if p.has_effect(id, "canto"):
		hooks.append("재이동")
	if p.is_v2() and p.battle.map[dest.y][dest.x] == "T":
		hooks.append("숲기습")
	var matchup_mult = p.matchup_multiplier(id, target)
	var matchup_lbl = p.matchup_tag(id, target)
	return {
		"damage": hit_dmg,
		"counter": back_dmg,
		"hit_pct": hit_pct,
		"crit_pct": crit_pct,
		"double_pct": dbl_pct,
		"counter_hit_pct": back_hit_pct,
		"first_strike": first_strike,
		"matchup_pct": int(round(matchup_mult * 100.0)),
		"matchup_tag": matchup_lbl,
		"hooks": hooks
	}

static func _cutin_line(p, id: String, tag: String, fallback: String) -> String:
	var lines = p.data.actors.get(id, {}).get("cutinLines", {})
	if lines is Dictionary and lines.has(tag):
		return str(lines[tag])
	return fallback

static func apply_strike(b, attacker: String, defender: String, base_dmg: int, counter: bool, source: Vector2i, target_pos: Vector2i, tag_label: String = "") -> bool:
	if not attacker in b.units or not defender in b.units:
		return false
	var hit_pct = hit_chance(b.p, b.units, attacker, defender, target_pos, source)
	if b.p.rules().get("rng_combat", false) and not b.state.roll(hit_pct):
		b.hits.append({
			"actor": attacker, "target": defender,
			"before": b.units[defender].hp, "hp": b.units[defender].hp,
			"amount": 0, "counter": counter, "miss": true,
			"message": "%s%s → %s   회피!" % [b.name_of(attacker), " 반격" if counter else "", b.name_of(defender)]
		})
		b.note(b.hits.back().message)
		return false
	var dmg = base_dmg
	var is_crit = false
	if not counter and b.p.rules().get("rng_combat", false):
		var cp = crit_chance(b.p, b.units, attacker, defender, target_pos, source)
		if b.state.roll(cp):
			is_crit = true
			dmg = maxi(1, int(ceil(dmg * 1.5)))
			b.state.queue_cutin(attacker, "crit", _cutin_line(b.p, attacker, "crit", "지금이다! 빈틈이 보인다!"))
	# MP shield hook: absorb up to half damage with MP
	if b.p.is_v2() and b.p.has_effect(defender, "mp_shield") and int(b.units[defender].get("mp", 0)) > 0:
		var absorb = mini(int(b.units[defender].mp), maxi(1, dmg / 2))
		b.units[defender].mp = int(b.units[defender].mp) - absorb
		dmg = maxi(1, dmg - absorb)
		b.note("%s MP방어 −%dMP" % [b.name_of(defender), absorb])
	b._change_hp(attacker, defender, -dmg, counter)
	var suffix = ""
	if is_crit:
		suffix = " [치명]"
	elif not tag_label.is_empty():
		suffix = " [" + tag_label + "]"
	var msg = "%s%s → %s   −%d%s" % [b.name_of(attacker), " 반격" if counter else "", b.name_of(defender), dmg, suffix]
	b.hits.back().message = msg
	b.hits.back()["crit"] = is_crit
	b.note(msg)
	var was_enemy = defender in b.units and b.units[defender].ai != ""
	var killed = b.units[defender].hp <= 0
	if killed:
		b.units.erase(defender)
		b.note(b.name_of(defender) + " 철수")
		b.on_unit_defeated(defender, was_enemy)
	return killed

static func resolve_combat(b, id: String, target: String):
	var src: Vector2i = b.units[id].pos
	var dst: Vector2i = b.units[target].pos
	var weather = b.state.weather
	if not b.p.is_v2():
		var hit = b.forecast(id, src, target)
		b._strike(id, target, hit[0], false)
		if hit[1]:
			b._strike(target, id, hit[1], true)
		return
	var det = forecast_detail(b.p, b.units, id, src, target, weather)
	# 1. Pre-strike if defender has first_strike
	if det.first_strike:
		var pre_dmg = damage(b.p, b.units, target, id, src, false, dst, weather)
		b.state.queue_cutin(target, "counter", _cutin_line(b.p, target, "counter", "먼저 치는 쪽이 이기는 법이지!"))
		apply_strike(b, target, id, pre_dmg, true, dst, src, "선제")
		if not id in b.units:
			return
	# 2. Primary attack
	var killed = apply_strike(b, id, target, det.damage, false, src, dst)
	# 2b. Catapult / Siege splash damage to enemies adjacent to impact tile
	if bool(b.p.class_info(b.p.kind(id)).get("splash", false)):
		var splash_dmg = maxi(1, int(round(det.damage * 0.6)))
		for other in b.units.keys():
			if other == target or not other in b.units:
				continue
			if b.units[other].ai != b.units[id].ai and Pathfinder.distance(dst, b.units[other].pos) == 1:
				apply_strike(b, id, other, splash_dmg, false, src, b.units[other].pos, "범위")
	# 3. Double attack (연격)
	if not killed and target in b.units and b.p.rules().get("rng_combat", false):
		if b.state.roll(det.double_pct):
			killed = apply_strike(b, id, target, maxi(1, int(det.damage * 0.75)), false, src, dst, "연격")
	# 4. Counterattack (if not already first_strike)
	if not killed and not det.first_strike and target in b.units and can_counter(b.p, b.units, id, target, src, dst):
		var c_dmg = damage(b.p, b.units, target, id, src, true, dst, weather)
		apply_strike(b, target, id, c_dmg, true, dst, src)
	# 5. Adjacent ally assist (협공)
	if not killed and target in b.units and id in b.units and b.units[id].ai == "":
		for ally_id in b.units:
			if ally_id == id or b.units[ally_id].ai != "":
				continue
			if b.p.has_effect(ally_id, "assist_attack") and Pathfinder.distance(b.units[ally_id].pos, dst) == 1:
				var a_dmg = maxi(1, int(damage(b.p, b.units, ally_id, target, dst, true, b.units[ally_id].pos, weather)))
				killed = apply_strike(b, ally_id, target, a_dmg, false, b.units[ally_id].pos, dst, "협공")
				break
	# 6. Award EXP + Weapon/Armor mastery EXP for player officers
	if id in b.units and b.units[id].ai == "" and b.p.kind(id) != "cart":
		var exp_gain = 45 if killed else 20
		var res = b.p.campaign.grant_exp(b.p.data, id, exp_gain)
		var w_res = b.p.campaign.grant_gear_exp(b.p.data, id, "weapon", 30 if killed else 20)
		if res.leveled_up or w_res.leveled_up:
			b.p.refresh_stats()
		if res.leveled_up:
			b.units[id].hp = mini(int(b.p.stats(id).hp), b.units[id].hp + 3)
			b.note("%s 레벨 업! Lv.%d" % [b.name_of(id), res.level])
		if w_res.leveled_up:
			b.note("%s 무기 숙련 Lv.%d (공격+1)" % [b.name_of(id), w_res.level])
	if target in b.units and b.units[target].ai == "" and b.p.kind(target) != "cart":
		var a_res = b.p.campaign.grant_gear_exp(b.p.data, target, "armor", 25)
		if a_res.leveled_up:
			b.p.refresh_stats()
			b.note("%s 방어구 숙련 Lv.%d (방어+1)" % [b.name_of(target), a_res.level])

static func known_skills(p, id: String) -> Array:
	if not p.is_v2():
		return []
	var table = p.skill_table()
	var list = []
	var known = p.stats(id).get("skills", []) + p.data.actors.get(id, {}).get("skills", [])
	for sid in known:
		if sid in table and not sid in list:
			list.append(sid)
	return list

static func available_skills(p, units: Dictionary, id: String) -> Array:
	if not p.is_v2():
		return []
	var table = p.skill_table()
	var list = []
	var known = p.stats(id).get("skills", []) + p.data.actors.get(id, {}).get("skills", [])
	for sid in known:
		if sid in table and not sid in list:
			var sk = table[sid]
			if int(units[id].get("mp", 0)) >= int(sk.get("mp", 0)):
				list.append(sid)
	return list

static func skill_def(p, id: String, skill_id: String = "") -> Dictionary:
	if p.is_v2():
		var table = p.skill_table()
		if not skill_id.is_empty() and skill_id in table:
			return table[skill_id]
		var known = p.stats(id).get("skills", []) + p.data.actors.get(id, {}).get("skills", [])
		for sid in known:
			if sid in table:
				return table[sid]
	var leg = LEGACY_SKILLS.get(p.kind(id))
	if leg != null:
		return {"id": "legacy", "name": leg[0], "range": [0 if leg[2] > 0 else 1, leg[1]], "power": leg[2], "mp": 0, "aoe": true, "once": true}
	return {}

static func cast_v2_skill(b, id: String, dest: Vector2i, skill_id: String, target: String) -> bool:
	var sk = skill_def(b.p, id, skill_id)
	if sk.is_empty():
		return false
	var mp_cost = int(sk.get("mp", 0))
	if int(b.units[id].get("mp", 0)) < mp_cost:
		return false
	var element = str(sk.get("element", ""))
	if element == "fire" and b.state.weather == "rain":
		return false
	if element == "scout":
		b.units[id].mp = int(b.units[id].get("mp", 0)) - mp_cost
		var rad = int(sk.get("radius", 3))
		var turns = int(sk.get("turns", 2))
		b.fog.add_flare(dest, rad, turns)
		b.fog.recompute(b.p, b.units, b.state.weather)
		b.state.queue_cutin(id, "skill", _cutin_line(b.p, id, "skill", "척후를 보내 전장의 안개를 걷어라!"))
		b.note("%s · %s (시야 개방 %d턴)" % [b.name_of(id), str(sk.get("name", "정찰")), turns])
		return true
	var affected = []
	var power = int(sk.get("power", 0))
	var r = sk.get("range", [1, 2])
	if bool(sk.get("aoe", false)):
		for other in b.units:
			var u = b.units[other]
			if id != other and not b.p.field.in_range(dest, u.pos, [1, r[1]], false):
				continue
			if power < 0 and u.ai != "" or power > 0 and u.ai == "" and b.p.kind(other) != "cart":
				affected.append(other)
	elif not target.is_empty() and target in b.units:
		affected.append(target)
	if affected.is_empty():
		return false
	b.units[id].mp = int(b.units[id].get("mp", 0)) - mp_cost
	var wis = int(b.p.stats(id).get("wis", 10))
	b.state.queue_cutin(id, "skill", _cutin_line(b.p, id, "skill", str(sk.get("name", "책략")) + " 발동!"))
	b.note("%s · %s (−%dMP)" % [b.name_of(id), str(sk.get("name", "책략")), mp_cost])
	for other in affected:
		if not other in b.units:
			continue
		if power < 0:
			var dmg = abs(power) + int((wis - 10) * 0.5)
			if element == "fire" and b.state.weather in ["sunny", "storm"]:
				dmg += 3
				b.state.set_tile_effect(b.units[other].pos, "burning", 2)
			elif element == "water" and b.state.weather == "rain":
				dmg += 4
			dmg = maxi(1, int(round((dmg - int(b.p.stats(other).get("wis", 10) * 0.3)) * b.p.matchup_multiplier(id, other))))
			b._strike(id, other, dmg, false)
		elif power > 0:
			var heal_amt = power + maxi(0, int((wis - 10) * 0.4))
			b._change_hp(id, other, heal_amt)
		var st_name = str(sk.get("status", ""))
		if not st_name.is_empty() and other in b.units:
			b.apply_status(other, st_name, int(sk.get("statusTurns", 2)))
	if b.units.has(id) and b.units[id].ai == "" and b.p.kind(id) != "cart":
		var res = b.p.campaign.grant_exp(b.p.data, id, 25)
		if res.leveled_up:
			b.p.refresh_stats()
			b.note("%s 레벨 업! Lv.%d" % [b.name_of(id), res.level])
	return true
