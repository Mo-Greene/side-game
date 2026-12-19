extends RefCounted

# Warcraft 2-style 3-state Fog of War integrated with height & Line-of-Sight.
# 0 = UNEXPLORED (black shroud), 1 = EXPLORED (dimmed terrain, enemies hidden), 2 = VISIBLE (clear)
const UNEXPLORED = 0
const EXPLORED = 1
const VISIBLE = 2

const DEFAULT_VISION = {
	"lord": 4, "emperor": 4, "horse": 5, "heavy_horse": 5, "horsearcher": 5,
	"bow": 4, "crossbow": 4, "spear": 3, "heavy_spear": 3, "marine": 3,
	"martial": 3, "bandit": 4, "strategist": 3, "medic": 3, "catapult": 3, "cart": 2
}

var size = Vector2i.ZERO
var explored = PackedByteArray()
var visible = PackedByteArray()
var active: bool = false

func reset(p):
	size = p.size
	active = bool(p.rules().get("fog_of_war", false))
	var count = size.x * size.y
	explored = PackedByteArray()
	explored.resize(count)
	visible = PackedByteArray()
	visible.resize(count)
	if not active:
		explored.fill(1)
		visible.fill(1)

func vision_range(p, id: String, pos: Vector2i, weather: String) -> int:
	var k = p.kind(id)
	var cls = p.class_info(k)
	var base = int(cls.get("vision", DEFAULT_VISION.get(k, 3)))
	if p.field.height(pos) >= 2:
		base += 1
	if weather in ["rain", "storm"]:
		base = maxi(2, base - 1)
	return base

func recompute(p, units: Dictionary, weather: String = "sunny"):
	var count = size.x * size.y
	if not active:
		if visible.size() != count:
			reset(p)
		return
	if visible.size() != count:
		reset(p)
	visible.fill(0)
	var width = size.x
	for id in units:
		var u = units[id]
		if u.ai != "":
			continue
		var origin: Vector2i = u.pos
		var rad = vision_range(p, id, origin, weather)
		for y in range(maxi(0, origin.y - rad), mini(size.y, origin.y + rad + 1)):
			var dy = absi(y - origin.y)
			var span = rad - dy
			for x in range(maxi(0, origin.x - span), mini(size.x, origin.x + span + 1)):
				var v = Vector2i(x, y)
				if not p.inside(v):
					continue
				var dist = absi(x - origin.x) + dy
				# Adjacent tiles always reveal (detecting forest ambushes), further tiles require LoS.
				if dist <= 1 or p.field.clear_line(origin, v):
					var idx = y * width + x
					visible[idx] = 1
					explored[idx] = 1

func state_at(v: Vector2i) -> int:
	if not active:
		return VISIBLE
	if v.x < 0 or v.y < 0 or v.x >= size.x or v.y >= size.y:
		return UNEXPLORED
	var idx = v.y * size.x + v.x
	if visible[idx] != 0:
		return VISIBLE
	if explored[idx] != 0:
		return EXPLORED
	return UNEXPLORED

func is_visible(v: Vector2i) -> bool:
	return state_at(v) == VISIBLE

func is_explored(v: Vector2i) -> bool:
	return state_at(v) >= EXPLORED

func unit_visible(units: Dictionary, id: String) -> bool:
	if not active or not id in units:
		return true
	if units[id].ai == "":
		return true
	return is_visible(units[id].pos)

func to_hex() -> String:
	return explored.hex_encode()

func from_hex(hex_str: String):
	if hex_str.is_empty():
		return
	var bytes = hex_str.hex_decode()
	if bytes.size() == explored.size():
		explored = bytes
