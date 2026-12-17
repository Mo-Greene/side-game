extends RefCounted

# Dijkstra pathfinder with bidirectional Zone of Control (ZoC) and cliff-aware rules.
const Pack = preload("res://game/pack.gd")
const DIRS = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]

var cost_grids = {}
var grid_size = Vector2i.ZERO

func _grid(p, id: String) -> PackedInt32Array:
	if grid_size != p.size:
		grid_size = p.size
		cost_grids.clear()
	var kind = p.kind(id)
	if not cost_grids.has(kind):
		var weights = PackedInt32Array()
		var group = p.class_group(kind)
		var legend = {}
		for key in p.data.terrain:
			var t = p.data.terrain[key]
			if kind in t.get("blocked", []) or group in t.get("blocked", []):
				legend[key] = 0
			elif kind in t.get("costByClass", {}):
				legend[key] = int(t.costByClass[kind])
			elif group in t.get("costByClass", {}):
				legend[key] = int(t.costByClass[group])
			elif t.cost == null:
				legend[key] = 0
			else:
				legend[key] = int(t.cost)
		for row in p.battle.map:
			for ch in row:
				weights.append(legend[ch])
		cost_grids[kind] = weights
	return cost_grids[kind]

static func exerts_zoc(p, units: Dictionary, id: String) -> bool:
	if not id in units:
		return false
	if p.kind(id) == "cart" or p.has_effect(id, "no_zoc"):
		return false
	var statuses = units[id].get("statuses", {})
	if statuses.has("confused") or statuses.has("paralyzed"):
		return false
	return true

static func zoc_map(p, units: Dictionary, mover_is_enemy: bool) -> Dictionary:
	var width: int = p.size.x
	var count: int = width * p.size.y
	var mask = PackedByteArray()
	mask.resize(count)
	var sources = {}
	var field = p.field
	var relief: bool = field.max_height > 0
	for uid in units:
		var u = units[uid]
		var unit_is_enemy: bool = u.ai != ""
		if unit_is_enemy == mover_is_enemy:
			continue
		if not exerts_zoc(p, units, uid):
			continue
		var upos: Vector2i = u.pos
		var uidx: int = upos.y * width + upos.x
		for d: Vector2i in DIRS:
			var n = upos + d
			if not p.inside(n):
				continue
			var nidx: int = n.y * width + n.x
			# Cliffs (height difference >= 2) break ZoC projection.
			if relief and field.climb(uidx, nidx) < 0:
				continue
			mask[nidx] = 1
			if not n in sources:
				sources[n] = []
			sources[n].append(uid)
	return {"mask": mask, "sources": sources}

static func faction_zoc_tiles(p, units: Dictionary, enemy_faction: bool) -> Dictionary:
	# enemy_faction=true returns tiles controlled by enemies (restricts allies).
	# enemy_faction=false returns tiles controlled by allies (restricts enemies).
	return zoc_map(p, units, not enemy_faction).sources

func paths(p, units: Dictionary, id: String, budget: int = -1, weather: String = "sunny") -> Dictionary:
	var start: Vector2i = units[id].pos
	var rules = p.rules()
	var zoc_on: bool = bool(rules.get("zoc", false)) and not p.has_effect(id, "ignore_zoc")
	var zoc_exit_allowed: bool = bool(rules.get("zoc_exit_allowed", true))
	var statuses = units[id].get("statuses", {})
	if budget == 0 or statuses.has("rooted") or statuses.has("paralyzed"):
		return {"costs": {start: 0}, "prev": {}, "zoc_stops": {}, "zoc_sources": {}}
	var width: int = p.size.x
	var count: int = width * p.size.y
	var weights: PackedInt32Array = _grid(p, id)
	var field = p.field
	var relief: bool = field.max_height > 0
	var dist = PackedInt32Array()
	dist.resize(count)
	dist.fill(2147483647)
	for u in units.values():
		dist[u.pos.y * width + u.pos.x] = -1
	var root: int = start.y * width + start.x
	dist[root] = 0
	var zoc = zoc_map(p, units, units[id].ai != "") if zoc_on else {"mask": PackedByteArray(), "sources": {}}
	var zoc_mask: PackedByteArray = zoc.mask
	var zoc_stops = {}
	var per_turn: int = int(p.stats(id).move)
	if statuses.has("move_up"):
		per_turn += 1
	var wb = p.weather_bonus(id, weather)
	per_turn = maxi(1, per_turn + int(wb.get("move", 0)))
	if budget == -1:
		budget = per_turn
	var long_range: bool = budget > per_turn
	var wet_weather: bool = bool(rules.get("weather", false)) and weather in ["rain", "storm"]
	# Negative cost and row-major index keep the cheapest entry at the end.
	var frontier: Array[int] = [-root]
	var costs = {start: 0}
	var prev = {}
	while not frontier.is_empty():
		var key: int = -frontier.pop_back()
		var idx: int = key % count
		@warning_ignore("integer_division")
		var distance_so_far: int = key / count
		if dist[idx] != distance_so_far:
			continue
		@warning_ignore("integer_division")
		var v = Vector2i(idx % width, idx / width)
		if zoc_on:
			if idx != root and zoc_mask[idx] == 1:
				zoc_stops[v] = true
				if not long_range:
					# Entering an opposing ZoC ends movement for this turn.
					continue
			elif idx == root and not zoc_exit_allowed and zoc_mask[root] == 1:
				# Strict mode: cannot leave enemy ZoC once engaged.
				continue
		for d: Vector2i in DIRS:
			var n = v + d
			if n.x < 0 or n.x >= width or n.y < 0 or n.y >= grid_size.y:
				continue
			var i = n.y * width + n.x
			if weights[i] == 0 or dist[i] < 0:
				continue
			var extra: int = field.climb(idx, i) if relief else 0
			if extra < 0:
				continue
			var weather_extra: int = 0
			if wet_weather:
				var tk = p.battle.map[n.y][n.x]
				if tk in ["w", "m"]:
					weather_extra = 1
			var zoc_penalty: int = 0
			if zoc_on and long_range and idx != root and zoc_mask[idx] == 1:
				zoc_penalty = 2
			var step = weights[i] + extra + weather_extra
			var total = distance_so_far + step + zoc_penalty
			if step > per_turn or total > budget or total >= dist[i]:
				continue
			dist[i] = total
			costs[n] = total
			prev[n] = v
			var priority = -(total * count + i)
			frontier.insert(frontier.bsearch(priority), priority)
	return {"costs": costs, "prev": prev, "zoc_stops": zoc_stops, "zoc_sources": zoc.sources}

static func route(prev: Dictionary, dest: Vector2i) -> Array:
	var path = [dest]
	while prev.has(path[0]):
		path.push_front(prev[path[0]])
	return path

static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
