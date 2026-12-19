extends RefCounted

# Tactical enemy AI supporting legacy (hold/chase/raid) and v2 (guard/support/kite)
# while strictly obeying ally Zone of Control (ZoC).
const Pack = preload("res://game/pack.gd")
const Pathfinder = preload("res://game/pathfinder.gd")

static func _order(v: Vector2i) -> int:
	return v.y * 26 + v.x

static func _better(a: Array, b: Array) -> bool:
	if b.is_empty():
		return true
	for i in a.size():
		if a[i] != b[i]:
			return a[i] < b[i]
	return false

static func plan(b, id: String) -> Array:
	var u = b.units[id]
	var p = b.p
	var stats = p.stats(id)
	var statuses = u.get("statuses", {})
	if statuses.has("confused") or statuses.has("paralyzed"):
		return [u.pos, "", [u.pos]]
	var ai: String = u.ai
	var chase: bool = ai != "hold"
	# Turn-limited area obeys ZoC hard-stop; long-range area plans multi-turn pursuit.
	var turn_area = b.paths(id, 0 if ai == "hold" else -1)
	var area = b.paths(id, 99999999 if chase else 0)

	# Support AI: heal injured enemy comrades first.
	if ai == "support" and "heal" in stats.get("skills", []) and u.heals > 0:
		var injured = ""
		var lowest_ratio = 0.75
		for other in b.units:
			var ou = b.units[other]
			if ou.ai == "" or other == id:
				continue
			var ratio = float(ou.hp) / float(p.stats(other).hp)
			if ratio < lowest_ratio:
				lowest_ratio = ratio
				injured = other
		if injured != "":
			var best_tile = u.pos
			var best_cost = 999999
			for tile in turn_area.costs:
				if p.field.in_range(tile, b.units[injured].pos, [1, 2], false) and turn_area.costs[tile] < best_cost:
					best_cost = turn_area.costs[tile]
					best_tile = tile
			if best_cost < 999999:
				return [best_tile, "heal:" + injured, Pathfinder.route(turn_area.prev, best_tile)]

	# Raid AI: head for undefended stores.
	if ai == "raid" and not b.stores.is_empty():
		var nearest = null
		for at in b.stores:
			var tile = Pack.coord(at)
			if tile in area.costs and (nearest == null or area.costs[tile] < area.costs[nearest]):
				nearest = tile
		if nearest != null:
			var stop = u.pos
			for tile in Pathfinder.route(area.prev, nearest):
				if tile in turn_area.costs:
					stop = tile
				else:
					break
			for other in b.units:
				if b.units[other].ai == "" and b.reaches(id, stop, b.units[other].pos):
					return [stop, other, Pathfinder.route(turn_area.prev, stop)]
			return [stop, "", Pathfinder.route(turn_area.prev, stop)]

	if stats.range == null:
		return [u.pos, "", [u.pos]]

	var best = []
	var pursuit = []
	var dest: Vector2i = u.pos
	var goal: Vector2i = u.pos
	var victim = ""
	var zoc_on: bool = bool(p.rules().get("zoc", false))
	var active_area = turn_area if zoc_on else area
	var pat = b.attack_pattern(id)
	var no_move_atk = bool(p.class_info(p.kind(id)).get("noMoveAttack", false))

	for other in b.units:
		var t = b.units[other]
		if t.ai != "":
			continue
		var escort = Pack.label(t.pos) in b.stores if ai == "raid" else other == p.battle.win.actor
		for tile in b.ring(t.pos, stats.range, true, pat):
			if not p.field.in_range(tile, t.pos, stats.range, true, pat):
				continue
			if no_move_atk and tile != u.pos:
				continue
			if tile in area.costs:
				var p_cost = area.costs[tile]
				var p_rank = [0 if escort else 1, p_cost, other, _order(tile)]
				if _better(p_rank, pursuit):
					pursuit = p_rank
					goal = tile
			if not tile in active_area.costs:
				continue
			var cost = active_area.costs[tile]
			if cost > stats.move:
				continue
			var hit = b.damage(id, other, t.pos, false, tile)
			var back = b.damage(other, id, tile, true, t.pos) if hit < t.hp and b.reaches(other, t.pos, tile) else 0
			var rank = []
			if ai == "kite":
				rank = [int(back > 0), -p.field.height(tile), 0 if hit >= t.hp else 1, -hit, cost, other, _order(tile)]
			else:
				rank = [0 if escort else (1 if hit >= t.hp else 2), cost, -hit, other, _order(tile)]
			if _better(rank, best):
				best = rank
				dest = tile
				victim = other

	# Guard AI: stay put unless a player unit is reachable this turn.
	if ai == "guard" and victim == "":
		return [u.pos, "", [u.pos]]

	if victim == "" and chase:
		var step_prev = turn_area.prev if zoc_on else area.prev
		for tile in Pathfinder.route(area.prev, goal):
			if tile in turn_area.costs:
				dest = tile
			else:
				break
		return [dest, "", Pathfinder.route(step_prev, dest) if dest in step_prev or dest == u.pos else Pathfinder.route(area.prev, dest)]

	var final_prev = active_area.prev
	return [dest, victim, Pathfinder.route(final_prev, dest)]
