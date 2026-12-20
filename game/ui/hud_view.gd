extends RefCounted

# Battle HUD: header, sidebar, unit/terrain cards, JoJo combat forecast, and status bar.
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
const CombatRules = preload("res://game/combat_rules.gd")

func draw_header(host):
	# Classic 1998 Win98/KOEI sunken-bevel top command bar
	host.box(0, 0, 1440, 87, Color("20262e"))
	host.box(0, 0, 1440, 2, Color("6c7787"))
	host.box(0, 83, 1440, 2, Color("0d1014"))
	host.box(0, 85, 1440, 2, Color("5a6473"))
	host.panel(24, 16, 54, 54, Color("8c271d"), host.GOLD, false)
	host.txt("魏", 24, 56, 34, host.PAPER, 54, 1, host.title)
	host.txt("삼국지 침착전", 92, 56, 30, host.GOLD, 238, 0, host.title)
	host.panel(340, 16, 684, 54, host.PANEL_ALT, host.EDGE, false)
	host.txt(host.pack.battle.name, 356, 52, 22, host.PAPER, 260, 0, host.title)
	host.box(626, 26, 2, 34, host.EDGE)
	var turn_label = "제 %02d/%02d 턴" % [host.b.turn, host.pack.battle.limit]
	if host.pack.rules().get("weather", false):
		turn_label += " · " + host.b.state.weather_name()
	host.txt(turn_label, 638, 51, 18, host.GOLD, 240, 1, host.bold)
	host.box(886, 26, 2, 34, host.EDGE)
	host.txt("아군 차례" if host.b.phase == "ally" else "적군 차례", 894, 51, 19, host.JADE if host.b.phase == "ally" else host.RED, 122, 1, host.bold)
	host.button("heights", "높이", 1040, 22, 78, 42, host.show_heights, host.b.phase != "ally" or host.motion != null)
	host.button("threat", "위협", 1127, 22, 78, 42, host.showing_threat, host.b.phase != "ally" or host.motion != null)
	host.button("fast", "속도 ×4" if host.fast else "속도 ×1", 1214, 22, 101, 42)
	host.button("menu", "군령", 1324, 22, 82, 42, false, host.b.phase != "ally" or host.motion != null)

func _draw_minimap(host, x: float, y: float, w: float, h: float):
	host.box(x, y, w, h, host.INK, host.BRONZE)
	var p = host.pack
	var sz = p.size
	if sz.x <= 0 or sz.y <= 0:
		return
	var step = minf((w - 8.0) / float(sz.x), (h - 8.0) / float(sz.y))
	var ox = x + (w - step * sz.x) * 0.5
	var oy = y + (h - step * sz.y) * 0.5
	host.minimap_rect = Rect2(ox, oy, step * sz.x, step * sz.y)
	host.minimap_step = step
	var t_colors = {".": Color("696b47"), "g": Color("5b7345"), "T": Color("365234"), "^": Color("54493f"), "#": Color("7d7468"), "G": Color("a68d5e"), "C": Color("947d54"), "B": Color("8f6e44"), "r": Color("9c865b"), "s": Color("8c7b56"), "p": Color("877d48"), "~": Color("2a5673"), "=": Color("7a5837"), "w": Color("476c78"), "m": Color("46574c")}
	for my in sz.y:
		for mx in sz.x:
			var v = Vector2i(mx, my)
			if not p.inside(v):
				continue
			var st = host.b.fog.state_at(v)
			var col = Color("0c0907")
			if st > 0:
				col = t_colors.get(p.battle.map[my][mx], Color("696b47"))
				if st == 1:
					col = col.darkened(0.55)
			host.draw_rect(Rect2(ox + mx * step, oy + my * step, step + 0.5, step + 0.5), col)
	var units = host.visible_units()
	for id in units:
		if not host.b.fog.unit_visible(units, id):
			continue
		var u = units[id]
		var dot = Color("e04535") if u.ai != "" else Color("4ca6ff")
		host.draw_rect(Rect2(ox + u.pos.x * step + 1, oy + u.pos.y * step + 1, maxf(3.0, step - 2), maxf(3.0, step - 2)), dot)

func goal_text(host) -> String:
	var w = host.pack.battle.win
	if w.get("type") == "defend":
		return "%d턴 창고 방어 또는 적 전멸" % host.pack.battle.limit
	if w.get("type") == "rout":
		return "모든 적 부대 격퇴"
	if w.get("type") == "choice":
		return "%s → %s 성문 점령" % [host.b.name_of(w.actor), w.at]
	return "%s → %s 도착" % [host.b.name_of(w.actor), w.at]

func draw_sidebar(host):
	var win = host.pack.battle.win
	var units = host.visible_units()
	# Classic 1998 Win98/KOEI right command dock
	host.box(1028, 87, 412, 764, Color("1c222a"))
	host.box(1028, 87, 2, 764, Color("0d1014"))
	host.box(1030, 87, 2, 764, Color("6c7787"))
	host.panel(1040, 100, 366, 142, host.PANEL, host.BRONZE, true)
	_draw_minimap(host, 1052, 112, 134, 116)
	host.txt("전황 · 목표", 1198, 132, 17, host.GOLD, 196, 0, host.title)
	host.txt(goal_text(host), 1198, 162, 17, host.PAPER, 198, 0, host.bold)
	if win.get("type") == "defend":
		host.txt("창고 " + ", ".join(host.b.stores), 1198, 192, 15, host.JADE, 198)
	elif win.get("type") == "choice":
		var safe = host.b.evacuated if host.motion == null else host.motion.evacuated
		var lost = win.rescue.any(func(person): return person not in units and person not in safe)
		host.txt("주민 손실" if lost else "탈출 %d/%d" % [safe.size(), win.rescue.size()], 1198, 192, 15, host.RED if lost else host.JADE, 198)
	elif host.b.fog.active:
		host.txt("전장의 안개 · 시야 탐색", 1198, 192, 14, host.GOLD, 198)
	elif not host.pack.battle.events.is_empty():
		var interact_ev = null
		for ev in host.pack.battle.events:
			if str(ev.get("trigger", "interact")) == "interact":
				interact_ev = ev
				break
		if interact_ev != null:
			var done = host.motion.fired if host.motion != null and host.motion.walking() else host.b.fired
			var state_txt = "완료" if interact_ev.id in done else ("종료" if host.b.turn > int(interact_ev.throughRound) else "%d턴까지" % int(interact_ev.throughRound))
			host.txt("%s %s · %s" % [interact_ev.at, interact_ev.label, state_txt], 1198, 192, 14, host.JADE, 198)
	if host.pack.is_v2():
		host.txt("왕", 1198, 224, 13, host.JADE, 20)
		host.alignment_bar(1218, 213, 148, 12, host.pack.campaign.alignment)
		host.txt("패", 1372, 224, 13, host.RED, 20)

	var id = host.inspect_id if host.motion == null else host.motion.focus()
	if id == "" and host.pack.inside(host.hover):
		var occ = host.visible_occupant(host.hover)
		if occ != "" and host.b.fog.unit_visible(units, occ):
			id = occ
	var looking = host.show_heights and id == "" and host.motion == null and host.pack.inside(host.hover) and host.b.fog.is_explored(host.hover)
	if id == "" or not id in units or not host.b.fog.unit_visible(units, id):
		id = host.pack.battle.loseOnDeath.front() if not host.pack.battle.loseOnDeath.is_empty() else win.actor
	host.panel(1040, 250, 366, 202, host.PANEL_ALT, host.BRONZE, true)
	if looking:
		draw_terrain_info(host, host.hover)
	elif id in units:
		var u = units[id]
		var s = host.pack.stats(id)
		host.box(1054, 264, 92, 96, host.INK, host.GOLD)
		host.portrait(id, Rect2(1057, 267, 86, 90))
		host.txt(host.b.name_of(id), 1160, 290, 23, host.PAPER, 230, 0, host.title)
		var kind = host.pack.class_name_of(host.pack.kind(id))
		var ai_names = {"hold": "고정", "raid": "약탈", "chase": "추격", "guard": "경계", "support": "지원", "kite": "유격"}
		var lv_tag = "Lv.%d" % host.pack.actor_level(id)
		var status = ai_names.get(u.ai, "완료" if u.used else lv_tag)
		host.txt("%s · %s · %s" % [kind, Pack.label(u.pos), status], 1160, 316, 15, host.RED if u.ai != "" else host.JADE, 232)
		# Classic JoJo-den 3-bar gauge: HP (green), MP (blue), EXP (gold)
		host.txt("HP %d/%d" % [u.hp, s.hp], 1160, 342, 14, host.PAPER, 90)
		host.box(1254, 331, 134, 10, host.INK, host.EDGE)
		host.box(1254, 331, 134 * u.hp / maxi(1, s.hp), 10, Color("c83e2b") if u.ai != "" else Color("3ca35a"))
		if host.pack.is_v2():
			var mp_max = maxi(1, int(s.get("mp", 1)))
			var mp_cur = int(u.get("mp", 0))
			host.txt("MP %d/%d" % [mp_cur, s.get("mp", 0)], 1160, 362, 14, host.JADE, 90)
			host.box(1254, 351, 134, 10, host.INK, host.EDGE)
			host.box(1254, 351, 134 * mp_cur / mp_max, 10, Color("387dc4"))
			var exp_cur = int(host.pack.campaign.roster.get(id, {}).get("exp", 0)) if u.ai == "" else 0
			host.txt("EXP %d" % exp_cur, 1054, 388, 14, host.GOLD, 96)
			host.box(1160, 377, 228, 10, host.INK, host.EDGE)
			host.box(1160, 377, 228 * clampi(exp_cur, 0, 100) / 100, 10, Color("d9a63a"))
		var r = "–" if s.range == null else (str(int(s.range[0])) if s.range[0] == s.range[1] else "%d~%d" % s.range)
		host.txt("공격 %d  방어 %d  이동 %d  사거리 %s" % [s.atk, s.def, s.move, r], 1054, 426, 16, host.MUTED, 338)
	draw_commands(host)
	host.panel(1040, 653, 366, 106, host.INK, host.EDGE, false)
	var last = host.b.logbook.slice(-3) if host.motion == null else host.motion.logbook
	for i in last.size():
		host.txt(last[i], 1056, 681 + i * 30, 17, host.PAPER if i == last.size() - 1 else host.MUTED, 338)
	if host.motion != null:
		host.button("skip", "이번 동작 건너뛰기   ·   Space", 1040, 772, 366, 58)
	else:
		host.button("end", "차례 종료    ·    %d명 남음" % host.b.remaining().size() if host.b.phase == "ally" else "적군 행동 중", 1040, 772, 366, 58, true, host.b.phase != "ally" or host.action != "")

func draw_terrain_info(host, v):
	var t = host.pack.terrain(v)
	var h = host.pack.field.height(v)
	host.txt("%s  ·  %s" % [Pack.label(v), t.name], 1059, 291, 24, host.GOLD, 327, 0, host.bold)
	var def_line = "높이 %d     방어 +%d" % [h, t.def]
	if int(t.get("defPct", 0)) > 0:
		def_line += " (+%d%%)" % int(t.defPct)
	if int(t.get("healPct", 0)) > 0:
		def_line += " · 회복 %d%%" % int(t.healPct)
	host.txt(def_line, 1059, 329, 19, host.PAPER, 332)
	var text = "통행 불가"
	if t.cost != null:
		var costs = []
		for kind in ["spear", "horse", "cart"]:
			var cost = Pack.terrain_cost(kind, t)
			costs.append(host.NAMES[kind] + " " + (str(cost) if cost else "불가"))
		text = "    ".join(costs)
	host.txt(text, 1059, 367, 18, host.JADE if t.cost != null else host.RED, 325)
	var cover = t.get("screen", 0)
	var desc = "일반 지형  ·  오르막 이동력 +1"
	var bonus = t.get("atkByClass", {})
	if not bonus.is_empty():
		var effects = []
		for unit_kind in bonus:
			effects.append("%s 공격 +%d" % [host.NAMES.get(unit_kind, unit_kind), bonus[unit_kind]])
		desc = "   ·   ".join(effects)
	elif cover > 0:
		desc = "시야 차단  ·  가림 높이 +%d" % cover
	elif t.get("ramp", false):
		desc = "오르막 추가 비용 없음"
	elif t.cost == null:
		desc = "통행 불가  ·  사격 통과"
	elif h > 0:
		desc = "아래쪽 공격 +2   원거리 사거리 +1"
	host.txt(desc, 1059, 417, 17, host.MUTED, 325)

func combat_modifiers(host, id, source, other) -> String:
	var to = host.b.units[other].pos
	var detail = []
	var dz = host.pack.field.height_bonus(source, to)
	if dz:
		detail.append(("고지" if dz > 0 else "오르막") + " %+d" % dz)
	if host.pack.stats(id).get("beats") == host.pack.kind(other):
		detail.append("상성 +3")
	var ground_atk = host.pack.terrain_attack(id, source)
	if ground_atk:
		detail.append(host.pack.terrain(source).name + " +%d" % ground_atk)
	var t = host.pack.terrain(to)
	if t.def:
		detail.append(t.name + " −%d" % t.def)
	if host.pack.is_v2():
		var det = host.b.forecast_detail(id, source, other)
		if not det.matchup_tag.is_empty():
			detail.append("상성 %s %d%%" % [det.matchup_tag, det.matchup_pct])
		var def_pct = host.pack.terrain_def_pct(other, to)
		if def_pct > 0:
			detail.append("%s 방어+%d%%" % [t.name, def_pct])
		var wb_a = host.pack.weather_bonus(id, host.b.state.weather)
		if int(wb_a.get("atkPct", 0)) != 0:
			detail.append("%s %+d%%" % [host.b.state.weather_name(), int(wb_a.atkPct)])
		for hk in det.hooks:
			detail.append(hk)
	if detail.is_empty():
		return "동일 고도  ·  지형 방어 없음"
	return "   ·   ".join(detail)

func draw_playback(host):
	var id = host.motion.focus()
	var ex = host.motion.active
	var label = {"wait": "대기", "event": host.motion.event_label, "potion": "회복약", "heal": "치료", "attack": "공격"}.get(host.motion.command, "")
	if host.motion.command == "skill":
		var sk = CombatRules.skill_def(host.pack, host.motion.actor)
		label = str(sk.get("name", "책략"))
	if ex != null and ex.counter:
		label = "반격"
	if host.motion.walking():
		label = "이동"
	var color = host.RED if id in host.motion.units and host.motion.units[id].ai != "" else host.JADE
	host.txt(host.b.name_of(id) + "  ·  " + label, 1058, 503, 22, color, 324, 0, host.bold)
	if host.motion.walking() or ex == null:
		host.txt("%s   →   %s" % [Pack.label(host.motion.path.front()), Pack.label(host.motion.path.back())], 1058, 548, 22, host.PAPER, 320)
	else:
		var hit = ex.hits.front()
		var victim = host.b.name_of(hit.target)
		if ex.hits.size() > 1:
			victim += " 외 %d부대" % (ex.hits.size() - 1)
		host.txt(victim, 1058, 542, 20, host.PAPER, 324)
		var message = "준비 중"
		if host.motion.elapsed >= ex.impact:
			if hit.get("miss", false):
				message = "회피!"
			else:
				message = "체력   %d → %d" % [hit.before, hit.hp]
				if hit.hp == 0:
					message += "    철수"
		elif host.motion.elapsed >= ex.release:
			message = {"bow": "발사", "horse": "돌격", "heal": "회복"}.get(ex.style, "공격")
		host.txt(message, 1058, 582, 19, host.GOLD, 324)
	host.box(1058, 608, 327, 5, host.INK)
	host.box(1058, 608, 327 * host.motion.elapsed / maxf(0.01, host.motion.duration), 5, color)

func draw_commands(host):
	host.panel(1040, 461, 366, 181, host.PANEL, host.BRONZE, true)
	if host.motion != null:
		draw_playback(host)
	elif host.b.phase == "enemy":
		host.txt("적군이 행동하고 있습니다.", 1060, 508, 20, host.RED)
	elif host.action != "":
		if host.action == "skill":
			var sk = CombatRules.skill_def(host.pack, host.selected, host.target)
			var sk_name = str(sk.get("name", "책략"))
			var cost_txt = "MP %d" % int(sk.get("mp", 0)) if host.pack.is_v2() else "전투당 1회"
			host.txt(sk_name + "  ·  " + cost_txt, 1058, 498, 21, host.GOLD, 323, 0, host.bold)
			var r = sk.get("range", [1, 2])
			var pwr = int(sk.get("power", 0))
			host.txt("거리 %d 이내 %s %d" % [r[1], "피해" if pwr < 0 else "회복", abs(pwr)], 1058, 535, 19)
			host.txt(", ".join(host.b.skill_targets(host.selected, host.dest, host.target).map(host.b.name_of)), 1058, 565, 17, host.JADE, 328)
		elif host.action == "potion":
			if host.pack.is_v2():
				var citem = host.b.next_consumable(host.selected, host.target)
				host.txt("%s 사용" % str(citem.get("name", "소모품")), 1058, 509, 21, host.JADE)
				host.txt(str(citem.get("desc", "체력을 회복합니다.")), 1058, 550, 18, host.PAPER, 326)
			else:
				host.txt("회복약  ·  체력 10 회복", 1058, 509, 21, host.JADE)
				host.txt("부대 공용 1개를 소모합니다.", 1058, 550, 19)
		elif host.action == "event":
			host.paragraph(host.b.event_at(host.selected, host.dest).warning, 1056, 489, 332, 16)
		elif host.action == "attack":
			var det = host.b.forecast_detail(host.selected, host.dest, host.target)
			host.txt(Pack.label(host.dest) + "에서 " + host.b.name_of(host.target) + " 공격", 1058, 491, 20, host.GOLD, 320, 0, host.bold)
			host.txt(combat_modifiers(host, host.selected, host.dest, host.target), 1058, 515, 16, host.JADE, 326)
			if host.pack.rules().get("rng_combat", false):
				host.txt("피해 %d  명중%d%%  치명%d%%  연격%d%%" % [det.damage, det.hit_pct, det.crit_pct, det.double_pct], 1058, 541, 17, host.PAPER, 334)
			else:
				host.txt("피해 %d    적 체력 %d → %d" % [det.damage, host.b.units[host.target].hp, maxi(0, host.b.units[host.target].hp - det.damage)], 1058, 541, 18, host.PAPER)
			var warning = "철수 위험" if det.counter >= host.b.units[host.selected].hp else "내 체력"
			host.txt("반격 %d    %s %d → %d" % [det.counter, warning, host.b.units[host.selected].hp, maxi(0, host.b.units[host.selected].hp - det.counter)], 1058, 566, 18, host.RED if det.counter else host.MUTED)
		else:
			host.txt(Pack.label(host.dest) + "에서 " + host.b.name_of(host.target) + " 치료", 1058, 509, 21, host.JADE, 315, 0, host.bold)
			host.txt("체력 %d → %d" % [host.b.units[host.target].hp, mini(host.pack.stats(host.target).hp, host.b.units[host.target].hp + 10)], 1058, 549, 20)
		host.button("back", "취소", 1056, 582, 122)
		host.button("confirm", "확정", 1190, 582, 200, 42, true)
	elif host.dest != Pack.INVALID:
		var evt = host.b.event_at(host.selected, host.dest)
		host.txt("%s  %s   높이 %d  /  이동 %d" % [Pack.label(host.dest), host.pack.terrain(host.dest).name, host.pack.field.height(host.dest), host.reach.costs[host.dest]], 1058, 496, 20, host.GOLD, 324, 0, host.bold)
		var v2_skills = CombatRules.known_skills(host.pack, host.selected) if host.pack.is_v2() else []
		if not evt.is_empty():
			host.button("event", evt.label, 1057, 516, 332, 47, true)
		elif host.pack.is_v2() and not v2_skills.is_empty():
			if v2_skills.size() == 1:
				var sid = v2_skills[0]
				var sk = CombatRules.skill_def(host.pack, host.selected, sid)
				host.txt("× 공격   + 치료   ·   책략 또는 대상 클릭", 1058, 522, 16, host.MUTED, 330)
				host.button("skill:" + sid, "%s (%dMP)" % [sk.name, int(sk.get("mp", 0))], 1056, 531, 184, 42, false, host.b.skill_targets(host.selected, host.dest, sid).is_empty())
				host.button("potion", "소모품 ×%d" % host.b.consumable_count(), 1248, 531, 142, 42, false, not host.b.can_drink(host.selected))
			else:
				# Multi-skill tactical grid (up to 3 skills + consumable)
				var show_n = mini(3, v2_skills.size())
				for si in show_n:
					var sid = v2_skills[si]
					var sk = CombatRules.skill_def(host.pack, host.selected, sid)
					var sx = 1056 + (si % 2) * 170
					var sy = 508 + (si >> 1) * 34
					host.button("skill:" + sid, "%s %d" % [sk.name, int(sk.get("mp", 0))], sx, sy, 164, 30, false, host.b.skill_targets(host.selected, host.dest, sid).is_empty())
				var last_x = 1056 + (show_n % 2) * 170
				var last_y = 508 + (show_n >> 1) * 34
				if v2_skills.size() >= 4:
					var sid4 = v2_skills[3]
					var sk4 = CombatRules.skill_def(host.pack, host.selected, sid4)
					host.button("skill:" + sid4, "%s %d" % [sk4.name, int(sk4.get("mp", 0))], last_x, last_y, 164, 30, false, host.b.skill_targets(host.selected, host.dest, sid4).is_empty())
				else:
					host.button("potion", "소모품 ×%d" % host.b.consumable_count(), last_x, last_y, 164, 30, false, not host.b.can_drink(host.selected))
		elif host.pack.level > 1 and host.pack.kind(host.selected) in Battle.SKILLS:
			var skill = Battle.SKILLS[host.pack.kind(host.selected)]
			host.txt("× 공격   + 치료   ·   표시된 대상 클릭", 1058, 522, 16, host.MUTED, 330)
			host.button("skill", skill[0] if host.selected not in host.b.techniques else "사용 완료", 1056, 531, 176, 42, false, host.b.skill_targets(host.selected, host.dest).is_empty())
			host.button("potion", "회복약 ×%d" % host.b.potions, 1242, 531, 148, 42, false, not host.b.can_drink(host.selected))
		elif host.hover in host.attack_area.obstacles:
			host.txt(host.barrier_text(host.hover), 1058, 534, 19, host.RED, 328, 0, host.bold)
			host.txt("빗금이 없는 위치를 확인하세요.", 1058, 562, 17, host.MUTED, 327)
		elif not host.marked.is_empty():
			host.txt("표시된 대상을 클릭하세요.", 1058, 535, 19)
			host.txt("× 공격    + 치료    빗금은 지형에 막힘", 1058, 563, 17, host.MUTED, 324)
		else:
			host.txt("대기하면 이동을 확정합니다.", 1058, 539, 19)
			if not host.attack_area.open.is_empty():
				host.txt("붉은색은 공격 가능한 칸입니다.", 1058, 567, 16, host.MUTED, 327)
		host.button("back", "취소", 1056, 582, 122)
		host.button("wait", "이동 · 대기", 1190, 582, 200, 42, true)
	elif host.selected != "":
		var other = host.b.occupant(host.hover) if host.pack.inside(host.hover) else ""
		if other in host.approaches:
			var move = host.approaches[other]
			host.txt(Pack.label(move.dest) + "에서 " + host.b.name_of(other) + " 대상", 1058, 502, 20, host.GOLD, 320, 0, host.bold)
			if move.action == "attack":
				var hit = host.b.forecast(host.selected, move.dest, other)
				host.txt("예상 피해 %d    반격 %d" % hit, 1058, 540, 19, host.PAPER, 329)
			else:
				host.txt("예상 회복 +%d" % mini(10, host.pack.stats(other).hp - host.b.units[other].hp), 1058, 540, 19, host.JADE)
			host.txt("클릭하면 확정 전에 확인할 수 있습니다.", 1058, 568, 16, host.MUTED, 330)
		elif host.hover in host.reach.get("zoc_stops", {}):
			host.txt("적 통제 구역 (ZoC)", 1058, 502, 20, host.RED, 323, 0, host.bold)
			host.txt("이 칸에 진입하면 이번 턴 이동이 멈춥니다.", 1058, 541, 17, host.PAPER, 329)
			host.txt("인접 공격·대기는 가능합니다.", 1058, 568, 16, host.MUTED, 329)
		else:
			host.txt("이동할 칸이나 대상을 선택하세요", 1058, 502, 20, host.GOLD, 323, 0, host.bold)
			host.txt("제자리 행동은 같은 칸을 클릭합니다.", 1058, 541, 17, host.PAPER, 329)
			if "heal" in host.pack.stats(host.selected).get("skills", []):
				host.txt("치료 %d회 남음 · 수레 제외" % host.b.units[host.selected].heals, 1058, 568, 17, host.JADE)
			else:
				host.txt("× 공격 가능     ·     대상 클릭 시 위치 추천", 1058, 568, 16, host.MUTED, 329)
		host.button("back", "선택 취소", 1056, 582, 334)
	elif host.inspect_id != "" and host.b.units[host.inspect_id].ai != "":
		var victim = host.inspected_order[1]
		var stop = host.inspected_order[0]
		host.txt("적 공격 범위  ·  예상 행동", 1058, 498, 21, host.RED, 320, 0, host.bold)
		var intent = Pack.label(stop) + "에서 대기"
		if victim != "" and not victim.begins_with("heal:"):
			var hit = host.b.forecast(host.inspect_id, stop, victim)
			intent = "%s → %s   피해 %d" % [Pack.label(stop), host.b.name_of(victim), hit[0]]
		elif victim.begins_with("heal:"):
			intent = "%s → %s 치료" % [Pack.label(stop), host.b.name_of(victim.trim_prefix("heal:"))]
		host.txt(intent, 1058, 537, 19, host.PAPER, 330)
		host.txt("현재 배치 기준입니다. 이동하면 달라집니다.", 1058, 566, 16, host.MUTED, 330)
		host.button("back", "살펴보기 종료", 1056, 582, 334)
	else:
		host.txt("부대를 선택하세요", 1058, 504, 22, host.GOLD, 320, 0, host.bold)
		if host.show_heights:
			host.txt("숫자는 높이, 붉은 선은 절벽입니다.", 1058, 542, 17, host.PAPER, 332)
			host.txt("× 통행 불가   ·   빈 칸에 마우스를 올리세요.", 1058, 570, 16, host.PAPER, 332)
		else:
			host.txt("파란 표식은 아군, 붉은 마름모는 적군입니다.", 1058, 542, 16, host.PAPER, 332)
			host.txt("G 높이 보기   ·   적 선택 시 위협 범위 표시", 1058, 570, 16, host.PAPER, 332)
		if host.can_undo():
			host.button("help", "전투 안내", 1056, 583, 122)
			host.button("undo", "한 수 취소   Ctrl+Z", 1190, 583, 200)
		else:
			host.button("help", "전투 안내", 1056, 583, 334)

func draw_status(host):
	# Classic Win98 sunken dual-slot status bar
	host.box(0, 851, 1440, 49, Color("20262e"))
	host.box(0, 851, 1440, 2, Color("6c7787"))
	host.panel(12, 858, 564, 36, host.PANEL_ALT, host.EDGE, false)
	host.panel(586, 858, 842, 36, host.PANEL_ALT, host.EDGE, false)
	var info = "전장  ·  " + host.pack.data.title
	if host.motion != null:
		info = host.b.name_of(host.motion.actor) + "   ·   " + Pack.label(host.motion.path.front()) + " → " + Pack.label(host.motion.path.back())
	elif host.pack.inside(host.hover):
		if not host.b.fog.is_explored(host.hover):
			info = "%s  미탐색 지역 (전장의 안개)" % Pack.label(host.hover)
		else:
			var t = host.pack.terrain(host.hover)
			var price = host.pack.cost(host.selected, host.hover) if host.selected != "" else t.cost
			var cost = "이동 %d" % price if price else "통행 불가"
			if host.selected != "" and host.hover in host.reach.costs:
				cost = "총 이동 %d" % host.reach.costs[host.hover]
				if host.hover in host.reach.get("zoc_stops", {}):
					cost += " (ZoC 정지)"
			if host.attack_area.has("blocked") and host.hover in host.attack_area.blocked:
				cost = host.barrier_text(host.hover)
			info = "%s  %s   높이 %d   %s   방어 +%d" % [Pack.label(host.hover), t.name, host.pack.field.height(host.hover), cost, t.def]
			var who = host.b.occupant(host.hover)
			if who != "" and host.b.fog.unit_visible(host.b.units, who):
				info += "    " + host.b.name_of(who)
	host.txt(info, 24, 883, 17, host.GOLD, 540)
	var hint = "파랑:이동  빨강:공격  우클릭:취소  M:상성표  Space:위협  G:높이  Esc:메뉴"
	if host.cell > host.fit_cell:
		hint = "%d%%  드래그/방향키 이동  Home:전체보기  M:상성표  Space:위협  Esc:메뉴" % roundi(host.cell * 100 / host.fit_cell)
	if host.motion != null:
		hint = "Space 동작 건너뛰기     F 속도 전환     F11 전체 화면"
	host.txt(hint, 598, 883, 16, host.MUTED, 818, 2)
