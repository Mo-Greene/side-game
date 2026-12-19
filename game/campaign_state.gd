extends RefCounted

# Persistent campaign progression across battles for schema v2 SRPG packs.
const SLOTS = ["weapon", "armor", "relic"]
const GROWTH_STEP = {"S": 3, "A": 2, "B": 1, "C": 1}

var roster = {}
var inventory = []
var codex = []
var gold = 0
var alignment = 0 # -100 (명분/충의) ~ +100 (실리/궤변)
var flags = {}

func reset(pack_data = {}):
	roster.clear()
	inventory.clear()
	codex.clear()
	gold = int(pack_data.get("startGold", 0))
	alignment = int(pack_data.get("startAlignment", 0))
	flags = {}
	for item_id in pack_data.get("startInventory", []):
		grant_item(item_id)

func ensure_actor(pack_data: Dictionary, id: String, base_level: int = 1) -> Dictionary:
	if id in roster:
		return roster[id]
	var actor = pack_data.get("actors", {}).get(id, {})
	var gear = {"weapon": "", "armor": "", "relic": ""}
	var default_gear = actor.get("gear", {})
	if default_gear is Dictionary:
		for slot in SLOTS:
			if default_gear.has(slot) and default_gear[slot] is String:
				gear[slot] = default_gear[slot]
				if not gear[slot].is_empty() and not gear[slot] in codex:
					codex.append(gear[slot])
	var entry = {
		"level": maxi(base_level, int(actor.get("level", base_level))),
		"exp": 0,
		"class": str(actor.get("class", "")),
		"gear": gear,
		"weapon_lv": 1,
		"weapon_exp": 0,
		"armor_lv": 1,
		"armor_exp": 0,
		"bonus": {"hp": 0, "mp": 0, "atk": 0, "def": 0, "wis": 0, "agi": 0, "luk": 0}
	}
	roster[id] = entry
	return entry

func grant_item(item_id: String):
	if item_id.is_empty():
		return
	inventory.append(item_id)
	if not item_id in codex:
		codex.append(item_id)

func earn_gold(amount: int):
	gold = maxi(0, gold + amount)

func buy_item(pack_data: Dictionary, item_id: String) -> bool:
	var items = pack_data.get("items", {})
	if not item_id in items:
		return false
	var price = int(items[item_id].get("price", 0))
	if price <= 0 or gold < price:
		return false
	gold -= price
	grant_item(item_id)
	return true

func consumables(pack_data: Dictionary) -> Array:
	var items = pack_data.get("items", {})
	var out = []
	for item_id in inventory:
		if item_id in items and str(items[item_id].get("slot", "")) == "consumable":
			out.append(item_id)
	return out

func consume_item(pack_data: Dictionary, preferred_id: String = "") -> Dictionary:
	var items = pack_data.get("items", {})
	var target_id = preferred_id
	if target_id.is_empty() or not target_id in inventory:
		var list = consumables(pack_data)
		if list.is_empty():
			return {}
		target_id = list.front()
	var idx = inventory.find(target_id)
	if idx < 0 or not target_id in items:
		return {}
	inventory.remove_at(idx)
	return items[target_id]

func unequip(actor_id: String, slot: String):
	if not actor_id in roster or not slot in SLOTS:
		return
	var current = str(roster[actor_id].gear.get(slot, ""))
	if not current.is_empty():
		inventory.append(current)
		roster[actor_id].gear[slot] = ""

func equip(pack_data: Dictionary, actor_id: String, item_id: String) -> bool:
	var items = pack_data.get("items", {})
	if not item_id in items or not actor_id in roster:
		return false
	var item = items[item_id]
	var slot = str(item.get("slot", "relic"))
	if not slot in SLOTS:
		return false
	var actor_gear = roster[actor_id].gear
	if actor_gear.get(slot, "") == item_id:
		unequip(actor_id, slot)
		return true
	# Unequip from inventory or another officer if unique
	var inv_idx = inventory.find(item_id)
	if inv_idx >= 0:
		inventory.remove_at(inv_idx)
	else:
		var prev_owner = find_owner(item_id)
		if prev_owner.is_empty():
			return false
		roster[prev_owner].gear[slot] = ""
	unequip(actor_id, slot)
	actor_gear[slot] = item_id
	if not item_id in codex:
		codex.append(item_id)
	return true

func find_owner(item_id: String) -> String:
	for id in roster:
		for slot in SLOTS:
			if roster[id].gear.get(slot, "") == item_id:
				return id
	return ""

func shift_alignment(delta: int):
	alignment = clampi(alignment + delta, -100, 100)

func alignment_label() -> String:
	if alignment <= -30:
		return "왕도 · 충의"
	if alignment >= 30:
		return "패도 · 간웅"
	return "중도"

func grant_exp(pack_data: Dictionary, id: String, amount: int) -> Dictionary:
	if amount <= 0:
		return {"gained": 0, "leveled_up": false, "level": roster.get(id, {}).get("level", 1)}
	var entry = ensure_actor(pack_data, id)
	entry.exp = int(entry.exp) + amount
	var leveled = false
	var actor = pack_data.get("actors", {}).get(id, {})
	var growth = actor.get("growth", {})
	while entry.exp >= 100:
		entry.exp -= 100
		entry.level = int(entry.level) + 1
		leveled = true
		entry.bonus.hp = int(entry.bonus.hp) + 3
		entry.bonus.mp = int(entry.bonus.mp) + 2
		entry.bonus.atk = int(entry.bonus.atk) + int(GROWTH_STEP.get(growth.get("str", "B"), 1))
		entry.bonus.def = int(entry.bonus.def) + int(GROWTH_STEP.get(growth.get("ldr", "B"), 1))
		entry.bonus.wis = int(entry.bonus.wis) + int(GROWTH_STEP.get(growth.get("int", "B"), 1))
		entry.bonus.agi = int(entry.bonus.agi) + int(GROWTH_STEP.get(growth.get("agi", "B"), 1))
		entry.bonus.luk = int(entry.bonus.luk) + int(GROWTH_STEP.get(growth.get("luk", "C"), 1))
	return {"gained": amount, "leveled_up": leveled, "level": entry.level}

func grant_gear_exp(pack_data: Dictionary, id: String, slot: String, amount: int) -> Dictionary:
	if amount <= 0 or not slot in ["weapon", "armor"]:
		return {"leveled_up": false, "level": 1}
	var entry = ensure_actor(pack_data, id)
	if str(entry.gear.get(slot, "")).is_empty():
		return {"leveled_up": false, "level": 1}
	var lv_key = slot + "_lv"
	var exp_key = slot + "_exp"
	var cur_lv = maxi(1, int(entry.get(lv_key, 1)))
	if cur_lv >= 9:
		return {"leveled_up": false, "level": 9}
	var cur_exp = int(entry.get(exp_key, 0)) + amount
	var leveled = false
	while cur_exp >= 100 and cur_lv < 9:
		cur_exp -= 100
		cur_lv += 1
		leveled = true
	entry[lv_key] = cur_lv
	entry[exp_key] = cur_exp
	return {"leveled_up": leveled, "level": cur_lv}

func promote(pack_data: Dictionary, id: String, next_class: String) -> bool:
	if not id in roster or not next_class in pack_data.get("classes", {}):
		return false
	roster[id]["class"] = next_class
	var b = roster[id].get("bonus", {})
	b["hp"] = int(b.get("hp", 0)) + 4
	b["atk"] = int(b.get("atk", 0)) + 1
	b["def"] = int(b.get("def", 0)) + 1
	roster[id]["bonus"] = b
	return true

func to_dict() -> Dictionary:
	return {
		"roster": roster.duplicate(true),
		"inventory": inventory.duplicate(),
		"codex": codex.duplicate(),
		"gold": gold,
		"alignment": alignment,
		"flags": flags.duplicate(true)
	}

func from_dict(d: Dictionary):
	roster = d.get("roster", {}).duplicate(true)
	inventory = d.get("inventory", []).duplicate()
	codex = d.get("codex", []).duplicate()
	gold = int(d.get("gold", 0))
	alignment = int(d.get("alignment", 0))
	flags = d.get("flags", {}).duplicate(true)
