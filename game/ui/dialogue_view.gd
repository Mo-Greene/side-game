extends RefCounted

# Dialogue overlay with mood portraits plus interactive Debate (설전) & Duel (일기토) choices.

func draw_dialogue(host):
	var lines = host.dialogue
	var entry = lines[host.line]
	var speaker = entry[0]
	var mood = entry[2] if entry.size() >= 3 else ""
	host.box(0, 0, 1440, 900, Color("0b080648"))
	host.panel(62, 612, 940, 218, Color("201712fa"), host.GOLD, true)
	host.box(89, 640, 151, 159, host.INK, host.GOLD)
	host.portrait(speaker, Rect2(91, 643, 147, 153), mood)
	host.txt(host.b.name_of(speaker), 265, 668, 26, host.GOLD, 236, 0, host.title)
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
	host.box(0, 0, 1440, 900, Color("0b0706d4"))
	host.panel(160, 110, 1120, 680, host.PANEL, host.GOLD, true)
	var heading = str(inter.get("title", "일기토" if is_duel else "설전 (舌戰)"))
	host.txt(heading, 200, 178, 34, host.RED if is_duel else host.GOLD, 1040, 1, host.title)
	host.box(210, 204, 1020, 1, host.BRONZE)
	var left_id = str(inter.get("left", ""))
	var right_id = str(inter.get("right", ""))
	if left_id in host.pack.data.actors:
		host.box(210, 230, 184, 184, host.INK, host.JADE)
		host.portrait(left_id, Rect2(214, 234, 176, 176), str(inter.get("leftMood", "normal")))
		host.txt(host.b.name_of(left_id), 210, 444, 22, host.JADE, 184, 1, host.title)
	if right_id in host.pack.data.actors:
		host.box(1046, 230, 184, 184, host.INK, host.RED)
		host.portrait(right_id, Rect2(1050, 234, 176, 176), str(inter.get("rightMood", "angry")))
		host.txt(host.b.name_of(right_id), 1046, 444, 22, host.RED, 184, 1, host.title)
	host.panel(418, 230, 604, 210, host.PANEL_ALT, host.BRONZE, false)
	host.paragraph(str(inter.get("prompt", "")), 440, 272, 560, 22, host.PAPER)
	host.txt("왕도", 480, 424, 15, host.JADE, 44, 0, host.bold)
	host.alignment_bar(528, 412, 384, 14, host.pack.campaign.alignment)
	host.txt("패도", 920, 424, 15, host.RED, 44, 0, host.bold)
	var choices = inter.get("choices", [])
	for i in choices.size():
		var ch = choices[i]
		var y = 472 + i * 94
		var tone = str(ch.get("tone", ""))
		var prefix = ""
		if tone == "noble":
			prefix = "[왕도]  "
		elif tone == "smug":
			prefix = "[패도]  "
		elif tone == "duel":
			prefix = "[일격]  "
		host.button("interact:" + str(i), prefix + str(ch.get("label", "선택")), 210, y, 1020, 52, i == 0)
		var sub = str(ch.get("hint", ""))
		if not sub.is_empty():
			host.txt(sub, 222, y + 76, 16, host.MUTED, 996)
