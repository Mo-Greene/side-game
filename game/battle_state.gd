extends RefCounted

# Deterministic battle state container with seeded RNG and snapshot support.
const Pack = preload("res://game/pack.gd")
const WEATHERS = ["sunny", "cloudy", "rain", "storm"]
const WEATHER_NAMES = {"sunny": "맑음", "cloudy": "흐림", "rain": "비", "storm": "강풍"}

var rng = RandomNumberGenerator.new()
var rng_seed: int = 0
var weather: String = "sunny"
var tile_effects = {} # "A1" -> {"type": "burning", "turns": 2}
var cutins = [] # [{"actor": id, "tag": "crit", "line": "..."}]
var active_interaction = {} # Pending debate or duel choice payload
var undo_snapshots = []

func init_rng(seed_val: int):
	rng_seed = seed_val
	rng.seed = seed_val

func roll(chance_pct: int) -> bool:
	if chance_pct >= 100:
		return true
	if chance_pct <= 0:
		return false
	return rng.randi_range(1, 100) <= chance_pct

func weather_for_turn(battle_data: Dictionary, turn: int) -> String:
	var pattern = battle_data.get("weatherPattern", [])
	if pattern is Array and not pattern.is_empty():
		var w = str(pattern[(turn - 1) % pattern.size()])
		if w in WEATHERS:
			return w
	return str(battle_data.get("weather", "sunny"))

func weather_name() -> String:
	return WEATHER_NAMES.get(weather, weather)

func set_tile_effect(v: Vector2i, kind: String, turns: int):
	tile_effects[Pack.label(v)] = {"type": kind, "turns": turns}

func tile_effect_at(v: Vector2i) -> Dictionary:
	return tile_effects.get(Pack.label(v), {})

func tick_tile_effects():
	for key in tile_effects.keys():
		tile_effects[key].turns = int(tile_effects[key].turns) - 1
		if weather == "rain" and tile_effects[key].type == "burning":
			tile_effects[key].turns = 0
		if tile_effects[key].turns <= 0:
			tile_effects.erase(key)

func queue_cutin(actor_id: String, tag: String, line: String):
	cutins.append({"actor": actor_id, "tag": tag, "line": line})

func pop_cutins() -> Array:
	var out = cutins.duplicate(true)
	cutins.clear()
	return out

static func serialize_units(units: Dictionary) -> Dictionary:
	var out = {}
	for id in units:
		var u = units[id].duplicate(true)
		u.pos = Pack.label(u.pos)
		out[id] = u
	return out

static func deserialize_units(raw: Dictionary) -> Dictionary:
	var out = {}
	for id in raw:
		var u = raw[id].duplicate(true)
		u.pos = Pack.coord(str(u.pos))
		u["hp"] = int(u.get("hp", 1))
		u["mp"] = int(u.get("mp", 0))
		u["heals"] = int(u.get("heals", 3))
		u["used"] = bool(u.get("used", false))
		u["statuses"] = u.get("statuses", {}).duplicate(true)
		out[id] = u
	return out

func to_dict(b) -> Dictionary:
	return {
		"units": serialize_units(b.units),
		"turn": b.turn,
		"phase": b.phase,
		"outcome": b.outcome,
		"flags": b.flags.duplicate(true),
		"fired": b.fired.duplicate(),
		"pending": b.pending.duplicate(true),
		"queue": b.queue.duplicate(),
		"logbook": b.logbook.duplicate(),
		"history": b.history.duplicate(true),
		"stores": b.stores.duplicate(),
		"evacuated": b.evacuated.duplicate(),
		"potions": b.potions,
		"techniques": b.techniques.duplicate(),
		"weather": weather,
		"tile_effects": tile_effects.duplicate(true),
		"rng_seed": str(rng_seed),
		"rng_state": str(rng.state),
		"fog_explored": b.fog.to_hex(),
		"active_interaction": active_interaction.duplicate(true)
	}

func from_dict(b, d: Dictionary) -> bool:
	if not d is Dictionary or not d.get("units") is Dictionary:
		return false
	b.units = deserialize_units(d.units)
	b.turn = int(d.get("turn", 1))
	b.phase = str(d.get("phase", "ally"))
	b.outcome = str(d.get("outcome", ""))
	b.flags = d.get("flags", {}).duplicate(true)
	b.fired = d.get("fired", []).duplicate()
	b.pending = d.get("pending", []).duplicate(true)
	b.queue = d.get("queue", []).duplicate()
	b.logbook = d.get("logbook", []).duplicate()
	b.history = d.get("history", []).duplicate(true)
	b.stores = d.get("stores", []).duplicate()
	b.evacuated = d.get("evacuated", []).duplicate()
	b.potions = int(d.get("potions", 0))
	b.techniques = d.get("techniques", []).duplicate()
	weather = str(d.get("weather", "sunny"))
	tile_effects = d.get("tile_effects", {}).duplicate(true)
	rng_seed = int(str(d.get("rng_seed", "0")))
	rng.seed = rng_seed
	if d.has("rng_state"):
		rng.state = int(str(d.rng_state))
	if d.has("fog_explored"):
		b.fog.from_hex(str(d.fog_explored))
	b.fog.recompute(b.p, b.units, weather)
	active_interaction = d.get("active_interaction", {}).duplicate(true)
	cutins.clear()
	return true

func push_undo(b):
	undo_snapshots.append(to_dict(b))
	if undo_snapshots.size() > 30:
		undo_snapshots.pop_front()

func pop_undo(b) -> bool:
	if undo_snapshots.is_empty():
		return false
	var snap = undo_snapshots.pop_back()
	return from_dict(b, snap)
