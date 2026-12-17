extends RefCounted

# Dialogue overlay with mood portraits plus interactive Debate (설전) & Duel (일기토) choices.

func draw_dialogue(host):
	var lines = host.dialogue
	var entry = lines[host.line]
	var speaker = entry[0]
	var mood = entry[2] if entry.size() >= 3 else ""
	host.box(0, 0, 1440, 900, Color("09110f35"))
	host.box(62, 612, 940, 218, Color("15292bfa"), host.GOLD)
	host.box(70, 620, 924, 202, Color.TRANSPARENT, host.EDGE)
	host.box(89, 640, 151, 159, Color("304340"), host.EDGE)
	host.portrait(speaker, Rect2(90, 644, 149, 149), mood)
	host.txt(host.b.name_of(speaker), 265, 668, 26, host.GOLD, 236, 0, host.bold)
	host.txt(str(host.pack.battle.get("setting", "후한 말")) + "   /   " + host.pack.data.title, 495, 664, 18, host.MUTED, 467, 2)
	host.paragraph(entry[1], 265, 715, 685, 23)
	host.txt("%d / %d" % [host.line + 1, lines.size()], 265, 795, 17, host.MUTED)
	host.button("back", "건너뛰기", 652, 764, 141)
	host.button("next", "다음  ›" if host.line + 1 < lines.size() else ("출진" if host.modal == "intro" else "결과"), 805, 764, 159, 42, true)
	if host.modal == "intro":
		host.button("menu", "메뉴", 1296, 23, 110)

func draw_interaction(host):
	var inter = host.b.state.active_interaction
	if inter.is_empty():
		return
	var is_duel = str(inter.get("kind", "debate")) == "duel"
	host.box(0, 0, 1440, 900, Color("071111cc"))
	host.box(160, 110, 1120, 680, host.INK, host.GOLD)
	host.box(169, 119, 1102, 662, Color.TRANSPARENT, host.EDGE)
	var heading = str(inter.get("title", "일기토" if is_duel else "설전 · 입털기"))
	host.txt(heading, 200, 178, 34, host.RED if is_duel else host.GOLD, 1040, 1, host.title)
	host.box(210, 204, 1020, 1, host.EDGE)
	var left_id = str(inter.get("left", ""))
	var right_id = str(inter.get("right", ""))
	if left_id in host.pack.data.actors:
		host.box(210, 230, 184, 184, Color("223a3a"), host.JADE)
		host.portrait(left_id, Rect2(214, 234, 176, 176), str(inter.get("leftMood", "normal")))
		host.txt(host.b.name_of(left_id), 210, 444, 22, host.JADE, 184, 1, host.bold)
	if right_id in host.pack.data.actors:
		host.box(1046, 230, 184, 184, Color("382423"), host.RED)
		host.portrait(right_id, Rect2(1050, 234, 176, 176), str(inter.get("rightMood", "angry")))
		host.txt(host.b.name_of(right_id), 1046, 444, 22, host.RED, 184, 1, host.bold)
	host.box(418, 230, 604, 210, Color("1a2f31"), host.EDGE)
	host.paragraph(str(inter.get("prompt", "")), 440, 272, 560, 22, host.PAPER)
	var align_txt = "현재 성향  ·  %s (%+d)" % [host.pack.campaign.alignment_label(), host.pack.campaign.alignment]
	host.txt(align_txt, 440, 420, 17, host.GOLD, 560, 1)
	var choices = inter.get("choices", [])
	for i in choices.size():
		var ch = choices[i]
		var y = 472 + i * 94
		var tone = str(ch.get("tone", ""))
		var prefix = ""
		if tone == "noble":
			prefix = "[명분]  "
		elif tone == "smug":
			prefix = "[궤변]  "
		elif tone == "duel":
			prefix = "[일격]  "
		host.button("interact:" + str(i), prefix + str(ch.get("label", "선택")), 210, y, 1020, 52, i == 0)
		var sub = str(ch.get("hint", ""))
		if not sub.is_empty():
			host.txt(sub, 222, y + 76, 16, host.MUTED, 996)
