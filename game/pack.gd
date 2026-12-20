extends RefCounted

const INVALID = Vector2i(-1, -1)
const Field = preload("res://game/field.gd")
const Assets = preload("res://game/assets.gd")
const CampaignState = preload("res://game/campaign_state.gd")
const AI_TYPES = ["hold", "chase", "raid", "guard", "support", "kite"]
var field
var data = {}
var battle = {}
var digest = ""
var size = Vector2i.ZERO
var folder = ""
var loadout = {"flags":{},"gear":{},"jobs":{},"order":[]}
var level = 1
var bonuses = {}
var portraits = {}
var assets = Assets.new()
var campaign = CampaignState.new()
const ITEMS = {"boots":["草鞋 · 짚신","move",1],"mirror":["호심경","def",2],"seal":["보물 · 청하인","atk",3]}
const JOBS = {"offense":["선봉","atk",2],"defense":["수비","def",2]}

func is_v2() -> bool:
	return int(data.get("schema", 1)) >= 2

func rules() -> Dictionary:
	var v2 = is_v2()
	var base = {
		"zoc": v2,
		"zoc_exit_allowed": true,
		"rng_combat": v2,
		"weather": v2,
		"terrain_affinity": v2,
		"fog_of_war": v2
	}
	var custom = data.get("rules", {})
	if custom is Dictionary:
		for k in custom:
			base[k] = custom[k]
	var battle_rules = battle.get("rules", {})
	if battle_rules is Dictionary:
		for k in battle_rules:
			base[k] = battle_rules[k]
	return base

func portrait(id, mood = ""):
	var key = id if mood == "" else id + ":" + mood
	if key in portraits:
		return portraits[key]
	portraits[key] = assets.portrait(folder, id, mood)
	return portraits[key]

func cutin(id, tag = ""):
	return assets.cutin(folder, id, tag)

func custom_sprite(id, pose = "idle"):
	return assets.unit_sprite(folder, id, pose)

func bgm(track_id):
	return assets.bgm(folder, track_id)

func officers():
	return battle.allies.keys().filter(func(id):return kind(id)!="cart")

func prepare(state):
	if not state is Dictionary or not state.get("flags") is Dictionary or not state.get("gear") is Dictionary or not state.get("jobs") is Dictionary or not state.get("order") is Array:
		return false
	loadout = state.duplicate(true)
	for value in loadout.flags.values():
		if not value is bool:
			return false
	var conditional = battle.get("reinforcement",{})
	if not conditional.is_empty() and loadout.flags.get(conditional.flag,false):
		battle.allies[conditional.actor] = conditional.at
		var gate = coord(conditional.open)
		battle.map[gate.y][gate.x] = conditional.get("openAs",".")
	field = Field.new()
	if field.load_map(battle,data.terrain)!="":
		return false
	var ids = officers()
	var used = []
	for id in loadout.gear:
		var item = loadout.gear[id]
		if not id in ids or not item in ITEMS or item in used or level < 2 or (item == "seal" and level < 3):
			return false
		used.append(item)
	for id in loadout.jobs:
		if level < 3 or not id in ids or not loadout.jobs[id] in JOBS:
			return false
	var slots = ids.map(func(id):return battle.allies[id])
	if loadout.order.is_empty():
		loadout.order = ids
	if loadout.order.size() != ids.size() or not ids.all(func(id):return id in loadout.order):
		return false
	for i in slots.size():
		var id = loadout.order[i]
		if not cost(id,coord(slots[i])):
			return false
		battle.allies[id] = slots[i]
	campaign = CampaignState.new()
	if loadout.has("campaign") and loadout.campaign is Dictionary:
		campaign.from_dict(loadout.campaign)
	else:
		campaign.reset(data)
		campaign.flags = loadout.flags.duplicate(true)
	for id in officers():
		campaign.ensure_actor(data, id, level)
	refresh_stats()
	return true

func item_table() -> Dictionary:
	return data.get("items", {})

func skill_table() -> Dictionary:
	return data.get("skills", {})

func trait_table() -> Dictionary:
	return data.get("traits", {})

func actor_gear(id: String) -> Dictionary:
	if id in campaign.roster:
		return campaign.roster[id].get("gear", {})
	var actor = data.get("actors", {}).get(id, {})
	return actor.get("gear", {})

func actor_effects(id: String) -> Array:
	var out = []
	var actor = data.get("actors", {}).get(id, {})
	var cls = data.get("classes", {}).get(kind(id), {})
	var traits_def = trait_table()
	for tid in actor.get("traits", []) + cls.get("traits", []):
		if not tid in out:
			out.append(tid)
		if tid in traits_def:
			for eff in traits_def[tid].get("effects", []):
				if not eff in out:
					out.append(eff)
	var items_def = item_table()
	var gear = actor_gear(id)
	for slot in gear:
		var item_id = str(gear[slot])
		if item_id in items_def:
			for eff in items_def[item_id].get("effects", []):
				if not eff in out:
					out.append(eff)
	return out

func has_effect(id: String, effect_name: String) -> bool:
	return effect_name in actor_effects(id)

func actor_level(id: String) -> int:
	if is_v2() and id in campaign.roster:
		return int(campaign.roster[id].get("level", level))
	var actor = data.get("actors", {}).get(id, {})
	return int(actor.get("level", level))

func refresh_stats():
	bonuses.clear()
	if not is_v2():
		for id in officers():
			var s = data.classes[kind(id)].duplicate(true)
			s.hp += 2*(level-1)
			s.atk += level-1
			for effect in [ITEMS.get(loadout.gear.get(id)),JOBS.get(loadout.jobs.get(id))]:
				if effect != null:
					s[effect[1]] += effect[2]
			bonuses[id] = s
		return
	var items_def = item_table()
	for id in data.actors:
		var cls = data.classes[kind(id)]
		var s = cls.duplicate(true)
		var actor = data.actors[id]
		var astats = actor.get("stats", {})
		var r_entry = campaign.roster.get(id, {})
		var b_stat = r_entry.get("bonus", {})
		var cur_lv = actor_level(id)
		var lv_delta = maxi(0, cur_lv - 1)
		# Five core stats: str(무력), int(지력), ldr(통솔), agi(민첩), luk(운)
		var stat_str = int(astats.get("str", 60))
		var stat_int = int(astats.get("int", 55))
		var stat_ldr = int(astats.get("ldr", 60))
		var stat_agi = int(astats.get("agi", 60))
		var stat_luk = int(astats.get("luk", 55))
		@warning_ignore("integer_division")
		s.hp = int(s.hp) + (stat_ldr - 50) / 10 + lv_delta * 2 + int(b_stat.get("hp", 0))
		@warning_ignore("integer_division")
		s["mp"] = int(s.get("mp", 16)) + (stat_int - 50) / 5 + lv_delta + int(b_stat.get("mp", 0))
		@warning_ignore("integer_division")
		s.atk = int(s.atk) + (stat_str - 55) / 8 + lv_delta + int(b_stat.get("atk", 0))
		@warning_ignore("integer_division")
		s.def = int(s.def) + (stat_ldr - 55) / 10 + int(b_stat.get("def", 0))
		@warning_ignore("integer_division")
		s["wis"] = int(s.get("wis", 10)) + (stat_int - 55) / 7 + int(b_stat.get("wis", 0))
		@warning_ignore("integer_division")
		s["agi"] = int(s.get("agi", 10)) + (stat_agi - 55) / 6 + int(b_stat.get("agi", 0))
		@warning_ignore("integer_division")
		s["luk"] = int(s.get("luk", 10)) + (stat_luk - 55) / 6 + int(b_stat.get("luk", 0))
		s["core"] = {"str": stat_str, "int": stat_int, "ldr": stat_ldr, "agi": stat_agi, "luk": stat_luk}
		var gear = actor_gear(id)
		for slot in gear:
			var item_id = str(gear[slot])
			if item_id in items_def:
				var it = items_def[item_id]
				for k in ["hp", "mp", "atk", "def", "wis", "agi", "luk", "move"]:
					if it.has(k):
						s[k] = int(s.get(k, 0)) + int(it[k])
				if slot == "weapon":
					s.atk = int(s.atk) + maxi(0, int(r_entry.get("weapon_lv", 1)) - 1)
				elif slot == "armor":
					s.def = int(s.def) + maxi(0, int(r_entry.get("armor_lv", 1)) - 1)
		for effect in [ITEMS.get(loadout.gear.get(id)), JOBS.get(loadout.jobs.get(id))]:
			if effect != null:
				s[effect[1]] = int(s.get(effect[1], 0)) + int(effect[2])
		s.hp = maxi(1, int(s.hp))
		s.mp = maxi(0, int(s.mp))
		s.atk = maxi(0, int(s.atk))
		s.def = maxi(0, int(s.def))
		s.move = maxi(1, int(s.move))
		bonuses[id] = s

func instance(stage, state):
	var copy = new()
	copy.folder = folder
	copy.digest = digest
	copy.data = data
	for entry in data.battles:
		if entry.id == stage:
			copy.level = int(entry.get("level",1))
			copy.battle = entry.duplicate(true)
			copy.size = Vector2i(entry.map[0].length(),entry.map.size())
			return copy if copy.prepare(state) else null
	return null

static func coord(s):
	if not s is String or s.length() < 2 or s.length() > 3 or not s.substr(1).is_valid_int():
		return INVALID
	var v = Vector2i(s.unicode_at(0) - 65, int(s.substr(1)) - 1)
	return v if v.x >= 0 and v.x < 26 and v.y >= 0 and label(v) == s else INVALID

static func label(v):
	return String.chr(65 + v.x) + str(v.y + 1)

func inside(v):
	return field.contains(v)

func terrain(v):
	return data.terrain[battle.map[v.y][v.x]]

func kind(id):
	if is_v2() and id in campaign.roster:
		var promoted = str(campaign.roster[id].get("class", ""))
		if not promoted.is_empty() and promoted in data.classes:
			return promoted
	return data.actors[id]["class"]

func class_info(kind_id: String) -> Dictionary:
	return data.get("classes", {}).get(kind_id, {})

func class_name_of(kind_id: String) -> String:
	var fallback = {"bow": "궁병", "spear": "창병", "horse": "기병", "medic": "의원", "cart": "수레"}
	return str(class_info(kind_id).get("name", fallback.get(kind_id, kind_id)))

func class_visual(kind_id: String) -> String:
	var vis = str(class_info(kind_id).get("visual", kind_id))
	return vis if vis in ["bow", "spear", "horse", "medic", "cart", "lord"] else "spear"

func class_group(kind_id: String) -> String:
	return str(class_info(kind_id).get("group", kind_id))

func class_tier(kind_id: String) -> int:
	return clampi(int(class_info(kind_id).get("tier", 1)), 1, 3)

func matchup_multiplier(attacker_id: String, defender_id: String) -> float:
	if not is_v2():
		return 1.0
	var table = data.get("matchups", {})
	if not table is Dictionary or table.is_empty():
		return 1.0
	var ak = kind(attacker_id)
	var dk = kind(defender_id)
	var ag = class_group(ak)
	var dg = class_group(dk)
	for a_key in [ak, ag]:
		if a_key in table and table[a_key] is Dictionary:
			var row = table[a_key]
			for d_key in [dk, dg]:
				if d_key in row:
					return float(row[d_key]) / 100.0
	return 1.0

func matchup_tag(attacker_id: String, defender_id: String) -> String:
	var m = matchup_multiplier(attacker_id, defender_id)
	if m >= 1.30:
		return "극상성"
	if m > 1.01:
		return "유리"
	if m < 0.99:
		return "불리"
	return ""

func available_promotions(id: String) -> Array:
	if not is_v2():
		return []
	var cls = class_info(kind(id))
	var req = int(cls.get("promoteLevel", 3))
	if actor_level(id) < req:
		return []
	var out = []
	for next_cls in cls.get("promotesTo", []):
		if next_cls in data.get("classes", {}):
			out.append(next_cls)
	return out

func stats(id):
	return bonuses.get(id,data.classes[kind(id)])

func terrain_affinity(id, v) -> float:
	if not rules().get("terrain_affinity", false) or not inside(v):
		return 1.0
	var t = terrain(v)
	var by_class = t.get("affinityByClass", {})
	if by_class is Dictionary:
		var k = kind(id)
		var g = class_group(k)
		if k in by_class:
			return float(by_class[k]) / 100.0
		if g in by_class:
			return float(by_class[g]) / 100.0
	return 1.0

func terrain_attack(id,v):
	var by_class = terrain(v).get("atkByClass",{})
	var k = kind(id)
	var g = class_group(k)
	if k in by_class:
		return int(by_class[k])
	return int(by_class.get(g, 0))

static func terrain_cost(unit_kind,t):
	if t.cost==null or unit_kind in t.get("blocked",[]):
		return 0
	return int(t.get("costByClass",{}).get(unit_kind,t.cost))

func cost(id, v):
	if not inside(v):
		return 0
	var t = terrain(v)
	var k = kind(id)
	var g = class_group(k)
	if k in t.get("blocked", []) or g in t.get("blocked", []):
		return 0
	var by_c = t.get("costByClass", {})
	if k in by_c:
		return int(by_c[k])
	if g in by_c:
		return int(by_c[g])
	if t.cost == null:
		return 0
	return int(t.cost)

func terrain_def_pct(id: String, v: Vector2i) -> int:
	if not inside(v):
		return 0
	var t = terrain(v)
	var pct = int(t.get("defPct", 0))
	var by_c = t.get("defPctByClass", {})
	if by_c is Dictionary:
		var k = kind(id)
		var g = class_group(k)
		if k in by_c:
			pct += int(by_c[k])
		elif g in by_c:
			pct += int(by_c[g])
	return pct

func terrain_heal_pct(v: Vector2i) -> int:
	if not inside(v):
		return 0
	return int(terrain(v).get("healPct", 0))

func weather_bonus(id: String, weather: String) -> Dictionary:
	if not rules().get("weather", false):
		return {}
	var table = data.get("weatherBonuses", {})
	if not table is Dictionary or not weather in table:
		return {}
	var row = table[weather]
	if not row is Dictionary:
		return {}
	var k = kind(id)
	var g = class_group(k)
	if k in row and row[k] is Dictionary:
		return row[k]
	if g in row and row[g] is Dictionary:
		return row[g]
	return {}

func read(path, level = ""):
	folder = path.get_base_dir()
	if not FileAccess.file_exists(path):
		return "팩 파일을 찾을 수 없습니다."
	var raw = FileAccess.get_file_as_string(path)
	digest = raw.sha256_text()
	var json = JSON.new()
	if json.parse(raw) != OK:
		return "JSON %d행 오류 · %s" % [json.get_error_line(), json.get_error_message()]
	return validate(json.data, level)

func _number(n, minimum = 1):
	return (n is float or n is int) and n >= minimum and n <= 9999 and int(n) == n

func _text(s):
	return s is String and not s.strip_edges().is_empty()

func _enemy(e):
	return e is Dictionary and data.actors.has(e.get("actor")) and e.get("ai") in AI_TYPES and cost(e.actor, coord(e.get("at"))) > 0

func _lines(lines):
	if not lines is Array:
		return false
	for line in lines:
		if not line is Array or line.size() < 2 or line.size() > 3 or not data.actors.has(line[0]) or not _text(line[1]):
			return false
	return true

func validate(d, level = ""):
	if not d is Dictionary or not _number(d.get("schema"), 1) or not int(d.get("schema")) in [1, 2] or not _text(d.get("id")) or not _text(d.get("title")) or not _text(d.get("version")):
		return "팩 이름, 버전 및 schema(1 또는 2)를 확인하세요."
	data = d
	for key in ["terrain","classes","actors"]:
		if not d.get(key) is Dictionary:
			return key + " 항목이 필요합니다."
	for t in d.terrain.values():
		if not t is Dictionary or not _text(t.get("name")) or not _number(t.get("def"),0) or not t.has("cost") or (t.cost != null and not _number(t.cost)) or not t.get("blocked",[]) is Array:
			return "지형 이름, 비용, 방어 값을 확인하세요."
		if not _number(t.get("screen",0),0) or t.get("screen",0)>8 or not t.get("ramp",false) is bool:
			return "지형의 시야 높이 또는 경사로 설정이 잘못되었습니다."
		if not t.get("costByClass",{}) is Dictionary:
			return "병종별 이동 비용 형식 오류"
		for unit_kind in t.get("costByClass",{}):
			if (not unit_kind in d.classes and not d.classes.values().any(func(c): return c.get("group","") == unit_kind)) or not _number(t.costByClass[unit_kind]):
				return "병종별 이동 비용 오류 · "+str(unit_kind)
		if not t.get("atkByClass",{}) is Dictionary:
			return "지형의 병종별 공격 보너스 형식 오류"
		for unit_kind in t.get("atkByClass",{}):
			if (not unit_kind in d.classes and not d.classes.values().any(func(c): return c.get("group","") == unit_kind)) or not _number(t.atkByClass[unit_kind],0):
				return "지형의 병종별 공격 보너스 오류 · "+str(unit_kind)
	if Field.VOID in d.terrain and d.terrain[Field.VOID].cost!=null:
		return "전장 밖은 이동할 수 없습니다."
	for c in d.classes.values():
		if not c is Dictionary or not c.has("range") or not c.get("skills",[]) is Array:
			return "병종 형식 오류"
		for key in ["hp","atk","def","move"]:
			if not _number(c.get(key), 0 if key in ["atk","def"] else 1):
				return "병종 수치 오류 · " + key
		var r = c.range
		if r != null and (not r is Array or r.size() != 2 or not _number(r[0]) or not _number(r[1],r[0])):
			return "사거리 형식 오류"
	for id in d.actors:
		var a = d.actors[id]
		if not _text(id) or not id.is_valid_filename() or id != id.get_file() or not a is Dictionary or not _text(a.get("name")) or not d.classes.has(a.get("class")):
			return "장수 이름 또는 병종 오류 · " + str(id)
	if not d.get("battles") is Array:
		return "전투 목록이 없습니다."
	var ids = []
	for b in d.battles:
		if not b is Dictionary or not _text(b.get("id")) or b.id in ids:
			return "전투 ID 누락 또는 중복"
		ids.append(b.id)
	if not d.get("start") in ids:
		return "시작 전투를 찾을 수 없습니다."
	var next_ids = {}
	for b in d.battles:
		next_ids[b.id]=b.get("next")
	for id in ids:
		var seen = {}
		var current=id
		while current!=null:
			if seen.has(current):
				return "전투 순환 연결 · "+str(current)
			seen[current]=true
			current=next_ids.get(current)
	for b in d.battles:
		battle = b
		if b.get("next") != null and not b.next in ids:
			return "다음 전투 ID 오류"
		if not _number(b.get("level",1)):
			return "전투 레벨 오류"
		var err = _check_battle()
		if err != "":
			return b.id + " · " + err
	for b in d.battles:
		if b.id == (d.start if level == "" else level):
			battle = b.duplicate(true)
			self.level = int(b.get("level",1))
			size = Vector2i(b.map[0].length(),b.map.size())
			if not prepare({"flags":{},"gear":{},"jobs":{},"order":[]}):
				return "출진 정보 오류"
			return ""
	return "전투 ID를 찾을 수 없습니다."

func _check_battle():
	var b = battle
	if not _text(b.get("name")) or not _number(b.get("limit")) or not b.get("map") is Array or b.map.is_empty() or b.map.size() > 50 or not _text(b.map[0]) or b.map[0].length() > 26:
		return "전장 이름, 제한 턴, 지도 크기를 확인하세요."
	size = Vector2i(b.map[0].length(),b.map.size())
	field = Field.new()
	var geometry = field.load_map(b,data.terrain)
	if geometry!="":
		return geometry
	if not b.get("allies") is Dictionary or not b.get("enemies") is Array or not b.get("loseOnDeath") is Array or not b.get("win") is Dictionary:
		return "배치 또는 목표가 없습니다."
	var placed = b.allies.duplicate()
	for e in b.enemies:
		if not _enemy(e) or placed.has(e.actor):
			return "적 배치 또는 행동 유형 오류"
		placed[e.actor] = e.at
	var used = []
	for id in placed:
		var at = placed[id]
		if not data.actors.has(id) or cost(id,coord(at)) == 0 or at in used:
			return "배치 불가 또는 중복 · %s %s" % [id, at]
		used.append(at)
	for id in b.loseOnDeath:
		if not b.allies.has(id):
			return "패배 대상이 출전하지 않습니다."
	if not b.allies.has(b.win.get("actor")) or not b.win.get("type","escort") in ["escort","defend","choice","rout"]:
		return "승리 조건 오류"
	if b.win.get("type") == "defend":
		if not b.win.get("stores") is Array or b.win.stores.size()!=2 or b.win.stores[0]==b.win.stores[1]:
			return "서로 다른 두 창고를 지정하세요."
		for at in b.win.stores:
			if not _reachable(b.win.actor,coord(at)):
				return "창고에 도달할 수 없습니다."
	elif b.win.get("type") != "rout" and not _reachable(b.win.actor,coord(b.win.get("at"))):
		return "목표 지점에 도달할 수 없습니다."
	if b.win.get("type") == "choice":
		if not b.win.get("rescue") is Array or b.win.rescue.is_empty():
			return "주민 목록이 필요합니다."
		var people = []
		for id in b.win.rescue:
			if id in people or id in b.loseOnDeath or id == b.win.actor or not id in b.allies or not _reachable(id,coord(b.win.get("exit"))):
				return "주민 또는 탈출구 오류"
			people.append(id)
	if b.has("reinforcement"):
		var r = b.reinforcement
		if not r is Dictionary or not data.actors.has(r.get("actor")) or r.actor in placed or not _text(r.get("flag")) or not cost(r.actor,coord(r.get("at"))) or r.at in used or not inside(coord(r.get("open"))) or not data.terrain.has("."):
			return "길잡이 또는 문 좌표 오류"
		placed[r.actor] = r.at
		var opened = r.get("openAs",".")
		if not opened is String or opened.length()!=1 or not opened in data.terrain or data.terrain[opened].cost==null:
			return "열린 성문 지형을 확인하세요."
	if not b.get("waves",[]) is Array:
		return "증원 목록 오류"
	for wave in b.get("waves",[]):
		if not _enemy(wave) or wave.actor in placed or not _number(wave.get("round")) or wave.round>b.limit:
			return "증원 시점 또는 장수 오류"
		placed[wave.actor] = wave.at
	if not _lines(b.get("intro")) or not b.get("outros") is Array or b.outros.is_empty():
		return "대화 형식 오류"
	for o in b.outros:
		if not o is Dictionary or not _lines(o.get("lines")) or (o.has("ifFlag") and not _text(o.ifFlag)):
			return "결과 대화 오류"
	if b.outros.back().has("ifFlag") or not b.get("events") is Array:
		return "기본 결말 또는 이벤트 목록 누락"
	var events = []
	for e in b.events:
		if not e is Dictionary or not _text(e.get("id")) or e.id in events or not e.get("effects") is Array:
			return "이벤트 형식 오류"
		var trig = str(e.get("trigger", "interact"))
		if trig == "interact":
			if not inside(coord(e.get("at"))) or not _number(e.get("throughRound")) or e.throughRound > b.limit or not _text(e.get("label")) or not _text(e.get("warning")) or e.get("once") != true:
				return "상호작용 이벤트 형식 오류"
			var goal = coord(e.at)
			if not officers().any(func(id):return _reachable(id,goal)):
				return "장수가 도달할 수 없는 상호작용 지점 · "+e.at
		elif trig == "adjacent":
			if not data.actors.has(e.get("actorA")) or not data.actors.has(e.get("actorB")):
				return "인접 이벤트 장수 오류"
		elif trig == "turnStart":
			if not _number(e.get("round")) or e.round > b.limit:
				return "턴 시작 이벤트 시점 오류"
		elif trig == "hpBelow":
			if not data.actors.has(e.get("actor")) or not _number(e.get("ratio"), 1):
				return "체력 조건 이벤트 오류"
		else:
			return "지원하지 않는 이벤트 트리거 · " + trig
		events.append(e.id)
		for f in e.effects:
			if not f is Dictionary:
				return "효과 형식 오류"
			var op = str(f.get("op", ""))
			if op == "reinforce":
				if not _enemy(f) or placed.has(f.actor) or f.get("when") != "nextEnemyStart" or not f.get("fallback",[]) is Array:
					return "증원 배치 오류"
				placed[f.actor] = f.at
				for at in f.get("fallback",[]):
					if not cost(f.actor,coord(at)):
						return "증원 대체 위치 오류"
			elif op == "setFlag":
				if not _text(f.get("key")) or not f.get("value") is bool:
					return "플래그 효과 오류"
			elif op in ["debate", "duel", "shiftAlignment", "applyStatus", "grantItem", "retreat", "dialogue", "weather"]:
				pass
			else:
				return "지원하지 않는 효과"
	return ""

func _reachable(id, goal):
	var q = [coord(battle.allies[id])]
	var seen = {q[0]:true}
	while not q.is_empty():
		var v = q.pop_front()
		if v == goal:
			return true
		for delta in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
			var n = v + delta
			if seen.has(n):
				continue
			var step = field.movement(v,n,cost(id,n))
			if step>0 and step<=data.classes[kind(id)].move:
				seen[n] = true
				q.append(n)
	return false
