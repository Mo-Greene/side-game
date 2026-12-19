extends RefCounted

# Camp screen supporting both schema v1 legacy loadout and schema v2 JoJo-style camp.
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")

var camp_id = ""
var reposition = false
var roster_page = 0
var shop_page = 0
var codex_page = 0
var gear_page = 0
var show_codex = false
var camp_tab = "roster" # "roster", "shop", "codex"

func reset(host):
	reposition = false
	roster_page = 0
	shop_page = 0
	codex_page = 0
	gear_page = 0
	show_codex = false
	camp_tab = "roster"
	camp_id = host.pack.loadout.order.front() if not host.pack.loadout.order.is_empty() else ""

func edit(host, key: String) -> bool:
	if key == "codex":
		camp_tab = "roster" if camp_tab == "codex" else "codex"
		show_codex = camp_tab == "codex"
		return true
	if key == "shop":
		camp_tab = "roster" if camp_tab == "shop" else "shop"
		show_codex = false
		return true
	var data = host.pack.loadout.duplicate(true)
	var order = data.order
	if key == "arrange":
		reposition = not reposition
		return true
	if key == "roster":
		roster_page = (roster_page + 1) % maxi(1, ceili(order.size() / 5.0))
		return true
	if key == "shop_page":
		var stock = host.pack.data.get("shop", [])
		shop_page = (shop_page + 1) % maxi(1, ceili(stock.size() / 5.0))
		return true
	if key == "codex_page":
		var relics = _relic_ids(host)
		codex_page = (codex_page + 1) % maxi(1, ceili(relics.size() / 5.0))
		return true
	if key == "gear_page":
		var usable = _usable_gear_ids(host)
		gear_page = (gear_page + 1) % maxi(1, ceili(usable.size() / 3.0))
		return true
	if key.begins_with("officer:"):
		var other = key.trim_prefix("officer:")
		if not reposition:
			camp_id = other
			return true
		var first = order.find(camp_id)
		var second = order.find(other)
		order[first] = other
		order[second] = camp_id
		reposition = false
	elif key.begins_with("v2buy:"):
		var buy_id = key.trim_prefix("v2buy:")
		if not host.pack.campaign.buy_item(host.pack.data, buy_id):
			return false
		data["campaign"] = host.pack.campaign.to_dict()
		var item_name = str(host.pack.item_table().get(buy_id, {}).get("name", buy_id))
		host.sound.cue("relic")
		host.tell(item_name + " 구매 완료")
	elif key.begins_with("v2promote:"):
		var next_cls = key.trim_prefix("v2promote:")
		if not next_cls in host.pack.available_promotions(camp_id):
			return false
		if not host.pack.campaign.promote(host.pack.data, camp_id, next_cls):
			return false
		data["campaign"] = host.pack.campaign.to_dict()
		host.sound.cue("promote")
		host.tell("%s → %s 승급 완료! (HP+4 공격+1 방어+1)" % [host.b.name_of(camp_id), host.pack.class_name_of(next_cls)])
	elif key.begins_with("v2gear:"):
		var item_id = key.trim_prefix("v2gear:")
		if not host.pack.campaign.equip(host.pack.data, camp_id, item_id):
			return false
		data["campaign"] = host.pack.campaign.to_dict()
		host.sound.cue("pick")
	elif key.begins_with("gear:"):
		var item = key.trim_prefix("gear:")
		var old = data.gear.find_key(item)
		if old != null:
			data.gear.erase(old)
		if old != camp_id:
			data.gear[camp_id] = item
	elif key.begins_with("job:"):
		var job = key.trim_prefix("job:")
		if data.jobs.get(camp_id) == job:
			data.jobs.erase(camp_id)
		else:
			data.jobs[camp_id] = job
	else:
		return false
	var revised = host.pack.instance(host.pack.battle.id, data)
	if revised == null:
		return false
	host.pack = revised
	host.b = Battle.new(host.pack)
	return true

func message(host) -> String:
	var briefings = host.pack.battle.get("campBriefings", [])
	if briefings is Array and not briefings.is_empty():
		for entry in briefings:
			if not entry.has("ifFlag") or host.pack.loadout.flags.get(entry.ifFlag, false):
				return str(entry.get("text", ""))
	if host.pack.battle.has("reinforcement"):
		return "봉화에 응답한 담소가 합류했습니다. 동문 H5가 열렸습니다." if host.pack.loadout.flags.get("beacon_lit", false) else "봉화가 꺼졌습니다. 동문이 닫혀 북쪽과 남쪽으로 우회해야 합니다."
	if host.pack.battle.win.get("type") == "choice":
		var guide = "담소와 함께 성에 도착했습니다." if host.pack.loadout.flags.get("beacon_lit", false) else "길잡이 담소가 합류했습니다."
		return guide + ("   두 창고 보존 · 회복약 1개" if host.b.potions else "   창고 한 곳 보존 · 추가 약재 없음")
	return str(host.pack.data.title)

func draw(host):
	host.box(0, 0, 1440, 900, Color("0d0907ea"))
	host.panel(120, 66, 1200, 768, host.PANEL, host.GOLD, true)
	host.txt("군영", 169, 139, 40, host.GOLD, 135, 0, host.title)
	host.txt(host.pack.battle.name, 302, 136, 30, host.PAPER, 310, 0, host.title)
	if host.pack.is_v2():
		var camp = host.pack.campaign
		host.txt("왕도", 622, 118, 14, host.JADE, 44, 0, host.bold)
		host.alignment_bar(664, 105, 160, 14, camp.alignment)
		host.txt("패도", 830, 118, 14, host.RED, 44, 0, host.bold)
		host.txt("%s  ·  %d금" % [camp.alignment_label(), camp.gold], 622, 146, 16, host.GOLD, 260, 1)
		host.button("shop", "장비 · 출진" if camp_tab == "shop" else "군영 상점", 944, 102, 156, 44, camp_tab == "shop")
		host.button("codex", "장비 · 출진" if camp_tab == "codex" else "보물 도감", 1112, 102, 156, 44, camp_tab == "codex")
	else:
		host.txt("부대 레벨  %02d" % host.pack.level, 973, 135, 23, host.JADE, 245, 2, host.bold)
	host.box(166, 164, 1105, 1, host.BRONZE)
	host.txt(message(host), 168, 205, 21, host.PAPER, 1100)
	if host.pack.is_v2() and camp_tab == "codex":
		_draw_codex(host)
	elif host.pack.is_v2() and camp_tab == "shop":
		_draw_shop(host)
	else:
		_draw_roster_and_detail(host)
	host.box(166, 739, 1105, 1, host.EDGE)
	host.button("menu", "메뉴", 169, 756, 156, 50)
	host.txt("출진 전 장비와 배치는 자동으로 저장됩니다.", 350, 790, 19, host.MUTED, 609)
	host.button("deploy", "출진   ›", 1040, 756, 229, 50, true)

func _relic_ids(host) -> Array:
	var items = host.pack.item_table()
	var out = []
	for item_id in items:
		if str(items[item_id].get("slot", "")) != "consumable":
			out.append(item_id)
	return out

func _usable_gear_ids(host) -> Array:
	var items = host.pack.item_table()
	var out = []
	for item_id in items:
		if str(items[item_id].get("slot", "")) == "consumable":
			continue
		if item_id in host.pack.campaign.inventory or host.pack.campaign.find_owner(item_id) != "":
			out.append(item_id)
	return out

func _draw_shop(host):
	var items = host.pack.item_table()
	var stock = host.pack.data.get("shop", [])
	var gold = host.pack.campaign.gold
	var pages = maxi(1, ceili(stock.size() / 5.0))
	shop_page = clampi(shop_page, 0, pages - 1)
	host.txt("군영 상점  ·  보유 군자금 %d금" % gold, 169, 255, 22, host.GOLD, 600, 0, host.bold)
	if pages > 1:
		host.button("shop_page", "다음 목록 (%d/%d)" % [shop_page + 1, pages], 1086, 226, 182, 38)
	var start = shop_page * 5
	for idx in mini(5, stock.size() - start):
		var item_id = str(stock[start + idx])
		if not item_id in items:
			continue
		var it = items[item_id]
		var price = int(it.get("price", 0))
		var owned = host.pack.campaign.inventory.count(item_id) + (1 if not host.pack.campaign.find_owner(item_id).is_empty() else 0)
		var y = 278 + idx * 86
		host.panel(168, y, 1100, 76, host.PANEL_ALT, host.BRONZE, false)
		host.txt("%s  (보유 %d)" % [str(it.get("name", item_id)), owned], 188, y + 32, 20, host.PAPER, 460, 0, host.bold)
		host.txt(str(it.get("desc", it.get("comment", ""))), 188, y + 60, 17, host.MUTED, 760)
		host.button("v2buy:" + item_id, "%d금 구매" % price, 1030, y + 16, 218, 44, gold >= price, gold < price)

func _draw_codex(host):
	var items = host.pack.item_table()
	var relics = _relic_ids(host)
	var unlocked = host.pack.campaign.codex.filter(func(x): return x in relics)
	var pages = maxi(1, ceili(relics.size() / 5.0))
	codex_page = clampi(codex_page, 0, pages - 1)
	host.txt("보물 도감  ·  수집 %d / %d" % [unlocked.size(), relics.size()], 169, 255, 22, host.GOLD, 520, 0, host.title)
	if pages > 1:
		host.button("codex_page", "다음 페이지 (%d/%d)" % [codex_page + 1, pages], 1068, 226, 200, 38)
	var start = codex_page * 5
	for idx in mini(5, relics.size() - start):
		var item_id = relics[start + idx]
		var it = items[item_id]
		var found = item_id in unlocked
		var y = 278 + idx * 86
		host.panel(168, y, 1100, 76, host.PANEL_ALT if found else host.INK, host.GOLD if found else host.EDGE, false)
		var slot_names = {"weapon": "무기", "armor": "방어구", "relic": "보물"}
		var title_s = "[%s] %s" % [slot_names.get(it.get("slot", "relic"), "보물"), str(it.get("name", item_id)) if found else "??? (미획득)"]
		host.txt(title_s, 188, y + 31, 20, host.GOLD if found else host.MUTED, 440, 0, host.bold)
		if found:
			host.txt(str(it.get("desc", "")), 640, y + 31, 17, host.JADE, 608, 2, host.bold)
		var comment = str(it.get("comment", it.get("desc", ""))) if found else ("획득처  ·  " + str(it.get("hint", "전장에서 조건을 달성해 획득하세요.")))
		host.txt(comment, 188, y + 60, 17, host.PAPER if found else host.MUTED, 1050)

func _draw_roster_and_detail(host):
	host.txt("교대할 장수를 선택하세요" if reposition else "출진 명단    /    배치 위치", 169, 259, 20, host.GOLD, 365, 0, host.bold)
	var data = host.pack.loadout
	for i in range(roster_page * 5, mini(data.order.size(), roster_page * 5 + 5)):
		var id = data.order[i]
		var y = 278 + i % 5 * 79
		host.button("officer:" + id, "", 168, y, 342, 70, id == camp_id)
		host.portrait(id, Rect2(176, y + 5, 60, 60))
		var color = Color("fff3d4") if id == camp_id else host.PAPER
		var can_promo = host.pack.is_v2() and not host.pack.available_promotions(id).is_empty()
		host.txt(host.b.name_of(id) + (" ★" if can_promo else ""), 248, y + 43, 22, host.GOLD if can_promo else color, 110, 0, host.bold)
		host.txt(host.pack.class_name_of(host.pack.kind(id)), 358, y + 42, 18, color, 82)
		host.txt(host.pack.battle.allies[id], 440, y + 43, 20, color, 62, 1, host.bold)
	if data.order.size() > 5:
		host.button("roster", "다음 명단", 168, 678, 145)
	if camp_id == "":
		return
	host.button("arrange", "교대 취소" if reposition else "배치 교대", 326, 678, 184, 42, reposition)
	var id = camp_id
	var s = host.pack.stats(id)
	host.box(556, 249, 180, 180, host.INK, host.GOLD)
	host.portrait(id, Rect2(558, 251, 176, 176))
	host.txt(host.b.name_of(id), 764, 285, 32, host.PAPER, 270, 0, host.title)
	if host.pack.is_v2():
		_draw_v2_detail(host, id, s)
	else:
		_draw_v1_detail(host, id, s, data)

func _draw_v2_detail(host, id: String, s: Dictionary):
	var r_entry = host.pack.campaign.roster.get(id, {"level": 1, "exp": 0, "gear": {}})
	host.txt("Lv.%d (EXP %d)  ·  %s" % [int(r_entry.get("level", 1)), int(r_entry.get("exp", 0)), host.pack.class_name_of(host.pack.kind(id))], 980, 280, 19, host.GOLD, 285, 2)
	host.txt("체력 %d   MP %d   공격 %d   방어 %d   이동 %d" % [s.hp, s.get("mp", 0), s.atk, s.def, s.move], 764, 326, 19, host.PAPER, 505)
	var core = s.get("core", {})
	host.txt("무력 %d  지력 %d  통솔 %d  민첩 %d  운 %d" % [core.get("str", 60), core.get("int", 55), core.get("ldr", 60), core.get("agi", 60), core.get("luk", 55)], 764, 360, 18, host.JADE, 505)
	var traits_def = host.pack.trait_table()
	var t_names = []
	for tid in host.pack.data.actors.get(id, {}).get("traits", []):
		t_names.append(str(traits_def.get(tid, {}).get("name", tid)))
	host.txt("고유 특성  ·  " + (", ".join(t_names) if not t_names.is_empty() else "없음"), 764, 396, 17, host.MUTED, 505)
	var promos = host.pack.available_promotions(id)
	if not promos.is_empty():
		for pi in mini(2, promos.size()):
			var pc = promos[pi]
			host.button("v2promote:" + pc, "전직 → " + host.pack.class_name_of(pc), 764 + pi * 246, 408, 232, 36, true)
	host.txt("장비 3슬롯 (무기 · 방어구 · 보물)  ·  클릭하여 장착/해제", 556, 466, 19, host.GOLD, 700, 0, host.bold)
	var gear = r_entry.get("gear", {})
	var items_def = host.pack.item_table()
	var slot_labels = [["weapon", "무기"], ["armor", "방어구"], ["relic", "보물"]]
	for idx in 3:
		var sl = slot_labels[idx][0]
		var eq_id = str(gear.get(sl, ""))
		var eq_name = str(items_def.get(eq_id, {}).get("name", "미장착")) if not eq_id.is_empty() else "미장착"
		var sl_header = slot_labels[idx][1]
		if not eq_id.is_empty() and sl in ["weapon", "armor"]:
			var mlv = int(r_entry.get(sl + "_lv", 1))
			var mexp = int(r_entry.get(sl + "_exp", 0))
			sl_header += "  Lv.%d (%d%%)" % [mlv, mexp]
		var x = 556 + idx * 241
		host.panel(x, 482, 222, 60, host.PANEL_ALT, host.BRONZE, false)
		host.txt(sl_header, x + 12, 504, 14, host.GOLD if not eq_id.is_empty() else host.MUTED, 198)
		host.txt(eq_name, x + 12, 530, 18, host.PAPER if not eq_id.is_empty() else host.MUTED, 198, 0, host.bold)
	var all_usable = _usable_gear_ids(host)
	var gpages = maxi(1, ceili(all_usable.size() / 3.0))
	gear_page = clampi(gear_page, 0, gpages - 1)
	host.txt("보유 장비 및 보물 (%d종)" % all_usable.size(), 556, 578, 18, host.GOLD, 480, 0, host.bold)
	if gpages > 1:
		host.button("gear_page", "다음 장비 (%d/%d)" % [gear_page + 1, gpages], 1072, 554, 188, 32)
	var gstart = gear_page * 3
	for i in mini(3, all_usable.size() - gstart):
		var item_id = all_usable[gstart + i]
		var it = items_def[item_id]
		var owner = host.pack.campaign.find_owner(item_id)
		var x = 556 + i * 241
		host.button("v2gear:" + item_id, str(it.get("name", item_id)), x, 596, 222, 48, owner == id)
		var desc = str(it.get("desc", ""))
		var own_txt = host.b.name_of(owner) if not owner.is_empty() else "보관함"
		host.txt("%s · %s" % [desc, own_txt], x, 672, 16, host.MUTED, 222, 1)

func _draw_v1_detail(host, id: String, s: Dictionary, data: Dictionary):
	var skill = Battle.SKILLS.get(host.pack.kind(id))
	var job = Pack.JOBS.get(data.jobs.get(id), ["기본"])[0]
	host.txt(job + "  ·  " + host.NAMES.get(host.pack.kind(id), host.pack.kind(id)), 1048, 280, 20, host.GOLD, 213, 2)
	host.txt("체력 %d    공격 %d    방어 %d    이동 %d" % [s.hp, s.atk, s.def, s.move], 764, 339, 20, host.PAPER, 500)
	if skill:
		host.txt("책략  ·  " + skill[0] + "   /   전투당 1회", 764, 383, 19, host.JADE, 490)
		host.txt("거리 %d 이내 %s %d" % [skill[1], "적 전체 피해" if skill[2] < 0 else "아군 장수 회복", abs(skill[2])], 764, 416, 18, host.MUTED, 490)
	host.txt("장신구     하나만 착용 · 다시 누르면 해제", 556, 477, 19, host.GOLD, 694, 0, host.bold)
	var i = 0
	for item in Pack.ITEMS:
		var owner = data.gear.find_key(item)
		var entry = Pack.ITEMS[item]
		var x = 556 + i * 241
		host.button("gear:" + item, entry[0], x, 495, 222, 48, owner == id, item == "seal" and host.pack.level < 3)
		var effect_name = {"move": "이동", "def": "방어", "atk": "공격"}[entry[1]]
		var current = host.b.name_of(owner) if owner != null else "미착용"
		host.txt("%s +%d  ·  %s" % [effect_name, entry[2], "3레벨 해금" if item == "seal" and host.pack.level < 3 else current], x, 574, 17, host.MUTED, 222, 1)
		i += 1
	host.txt("전직     3레벨부터 군영에서 변경 가능", 556, 624, 19, host.GOLD, 710, 0, host.bold)
	host.button("job:offense", "선봉  ·  공격 +2", 556, 645, 229, 48, job == "선봉", host.pack.level < 3)
	host.button("job:defense", "수비  ·  방어 +2", 797, 645, 229, 48, job == "수비", host.pack.level < 3)
