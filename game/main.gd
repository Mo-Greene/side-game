extends "res://game/canvas.gd"

const Archive = preload("res://game/archive.gd")
const HudView = preload("res://game/ui/hud_view.gd")
const CampView = preload("res://game/ui/camp_view.gd")
const DialogueView = preload("res://game/ui/dialogue_view.gd")
const CutinView = preload("res://game/ui/cutin_view.gd")

var archive = Archive.new()
var sound = preload("res://game/sound.gd").new()
var hud = HudView.new()
var camp_view = CampView.new()
var dialogue_view = DialogueView.new()
var cutin_view = CutinView.new()

var line = 0
var dialogue = []
var notice = ""
var notice_until = 0.0
var next_step = 0.0
var page = 0
var previous = ""
var showing_threat = false
var terrain_guide = false
var active_index = -1
var menu_return = ""
var editor = null
var list_return = "menu"
var continue_slots = {}
var minimap_rect = Rect2()
var minimap_step = 1.0
var weather_redraw = 0.0
const RIVER = preload("res://art/river.png")

func _ready():
	add_child(sound)
	init_canvas()
	archive.scan()
	var first = archive.initial()
	if "--verify" in OS.get_cmdline_user_args():
		var path = archive.root.path_join("river/pack.json")
		var external = first != null and FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).sha256_text() == first.digest
		var valid = first != null and first.battle.id == first.data.start and Battle.new(first).units.size() > 0
		var portrait_count = 0
		if first:
			for id in first.data.actors:
				if first.portrait(id):
					portrait_count += 1
			for stage in first.data.battles:
				var stage_pack = first.instance(stage.id, {"gear": {}, "jobs": {}, "flags": {}, "order": []})
				if stage_pack == null or Battle.new(stage_pack).units.is_empty():
					valid = false
		print("RiverBanner check: valid=", valid, " external=", external, " root=", archive.root, " title=", first.data.title if first != null else "", " stages=", first.data.battles.size() if first else 0, " portraits=", portrait_count)
		get_tree().quit(0 if valid and external else 1)
		return
	if first == null:
		modal = "packs"
	else:
		start(first)
		modal = "home"

func start(data, prepare_camp = false):
	pack = data.instance(data.battle.id, data.loadout)
	layout_board()
	b = Battle.new(pack)
	clear_selection()
	motion = null
	cutin_view.clear()
	showing_threat = false
	threat.clear()
	set_dialogue(pack.battle.intro)
	notice = ""
	modal = "intro" if not pack.battle.intro.is_empty() else ""
	if prepare_camp:
		modal = "camp"
		camp_view.reset(self)
		if not archive.save(b, "camp"):
			tell("군영을 저장하지 못했습니다.")
	var track = str(pack.battle.get("bgm", ""))
	var ext_bgm = pack.bgm(track) if not track.is_empty() else null
	if ext_bgm != null:
		sound.play_bgm(ext_bgm)
	elif prepare_camp:
		sound.play_theme("camp")
	elif pack.battle.id in ["puyang_night", "guandu_clash"]:
		sound.play_theme("boss")
	else:
		sound.play_theme("march")
	queue_redraw()

func set_dialogue(lines):
	line = 0
	dialogue.clear()
	for pair in lines:
		var mood = str(pair[2]) if pair.size() >= 3 else ""
		var chunk = ""
		for ch in pair[1]:
			var candidate = chunk + ch
			if face.get_multiline_string_size(candidate, 0, 685, 23, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y > face.get_height(23) * 2 + 1:
				dialogue.append([pair[0], chunk, mood])
				chunk = ch.strip_edges()
			else:
				chunk = candidate
		if not chunk.is_empty():
			dialogue.append([pair[0], chunk, mood])

func clear_selection():
	selected = ""
	reach = {}
	approaches = {}
	inspected_threat = {}
	inspected_order = []
	inspect_id = ""
	clear_choice()

func clear_choice():
	direct_order = false
	dest = Pack.INVALID
	attack_area = {}
	marked = {}
	target = ""
	action = ""

func select(id):
	if motion != null or cutin_view.active() or b.phase != "ally" or not id in b.units:
		return
	if not b.fog.unit_visible(b.units, id):
		return
	clear_selection()
	notice = ""
	inspect_id = id
	if b.available(id):
		sound.cue("pick")
		selected = id
		reach = b.paths(id)
		approaches = b.approaches(id, reach)
	elif id != "" and b.units[id].ai == "":
		tell("이미 행동했거나 행동 불능 상태입니다.")
	else:
		inspected_threat = b.threat_for(id)
		inspected_order = b.plan(id)
	queue_redraw()

func tell(s):
	notice = s
	notice_until = clock_time + 3
	queue_redraw()

func cancel():
	if motion != null or cutin_view.active():
		return
	if modal in ["home", "interaction"]:
		return
	if modal == "resume":
		modal = "home"
	elif modal in ["intro", "outro"]:
		modal = "" if modal == "intro" else "result"
	elif modal == "packs":
		if b != null:
			modal = list_return
	elif modal in ["result", "camp"]:
		open_menu()
		return
	elif modal in ["reset", "help", "matchup", "switch", "return_home"]:
		modal = previous
	elif modal == "menu":
		modal = menu_return
	elif modal != "":
		modal = ""
	elif action != "":
		if direct_order:
			clear_choice()
		else:
			action = ""
			target = ""
			attack_area = b.attack_area(selected, dest)
	elif dest != Pack.INVALID:
		clear_choice()
	elif inspect_id != "":
		clear_selection()
	else:
		open_menu()
	queue_redraw()

func open_menu():
	menu_return = modal
	modal = "menu"
	queue_redraw()

func board_click(v):
	if motion != null or cutin_view.active() or b.phase != "ally" or not pack.inside(v) or modal != "":
		return
	if action != "":
		# Double-clicking the already-targeted enemy/ally commits immediately!
		if action in ["attack", "heal"] and target != "" and target in b.units and b.units[target].pos == v:
			commit()
			return
		return
	notice = ""
	var id = b.occupant(v)
	if id != "" and not b.fog.unit_visible(b.units, id):
		id = ""
	if dest == Pack.INVALID and id in approaches:
		dest = approaches[id].dest
		marked = b.targets(selected, dest)
		target = id
		action = marked[id]
		direct_order = true
		sound.cue("pick")
		return
	if dest != Pack.INVALID:
		if v == dest and selected in marked:
			id = selected
		elif id == selected and v != dest:
			id = ""
		if id in marked:
			target = id
			action = marked[id]
			return
	if selected != "" and v in reach.costs:
		dest = v
		marked = b.targets(selected, dest)
		attack_area = b.attack_area(selected, dest)
		return
	if attack_area.has("blocked") and v in attack_area.blocked:
		tell(barrier_text(v) + "   ·   다른 위치를 고르세요.")
		return
	if id != "":
		if selected != "" and b.units[id].ai != "":
			tell("이번 이동으로는 닿지 않습니다." if dest == Pack.INVALID else "이 위치에서는 닿지 않습니다. 우클릭으로 이동 칸을 다시 고르세요.")
		else:
			select(id)
	elif selected != "":
		tell("이동 범위를 벗어났거나 길이 막혔습니다.")
	else:
		clear_selection()

func play_order(view, path, what, skill_id = ""):
	view.resolve(b, path, what, skill_id)
	var queued_cutins = b.state.pop_cutins()
	if not reduced and not queued_cutins.is_empty():
		cutin_view.trigger(queued_cutins)
	if cell > fit_cell and not reduced:
		var focus_tiles = path.duplicate()
		for hit in b.hits:
			if hit.target != view.actor:
				focus_tiles.append(view.units[hit.target].pos)
		frame_tiles(focus_tiles)
	motion = view
	buttons.clear()
	notice = ""
	if reduced:
		motion.advance(motion.duration)
		if not motion.cues.is_empty():
			sound.cue(motion.cues.back()[1])
		finish_order()
	queue_redraw()

func finish_order():
	if motion != null:
		var route = motion.path
		if route.size() > 1 and route.back().x != route[-2].x:
			facings[motion.actor] = route.back().x < route[-2].x
		for ex in motion.exchanges:
			if ex.from.x != ex.to.x:
				facings[ex.actor] = ex.from.x > ex.to.x
				if ex.hits.front().amount < 0:
					facings[ex.hits.front().target] = ex.to.x > ex.from.x
	motion = null
	buttons.clear()
	next_step = 0.10
	if b.phase == "ally":
		update_threat()
	if not b.state.active_interaction.is_empty():
		modal = "interaction"
		queue_redraw()
		return
	if b.outcome != "":
		sound.stop_bgm()
		sound.cue("win" if b.outcome == "win" else "lose")
		if b.outcome == "win" and not archive.save(b, "auto"):
			tell("전투 결과 저장 실패")
		set_dialogue(b.outro() if b.outcome == "win" else [])
		modal = "outro" if not dialogue.is_empty() else "result"
	queue_redraw()

func commit():
	if motion != null or cutin_view.active() or selected == "" or dest == Pack.INVALID or dest not in reach.costs:
		return
	var view = Playback.new(b, selected)
	var path = Battle.route(reach.prev, dest)
	var what = action
	var skill_arg = target if what == "skill" else ""
	if not b.act(selected, dest, action, target):
		tell("지금 실행할 수 없는 행동입니다.")
		clear_selection()
		return
	clear_selection()
	play_order(view, path, what, skill_arg)

func update_threat():
	threat.clear()
	if not showing_threat or b.phase != "ally":
		return
	for id in b.units:
		if b.units[id].ai != "" and b.fog.unit_visible(b.units, id):
			threat.merge(b.threat_for(id))

func can_undo():
	return modal == "" and motion == null and not cutin_view.active() and b.phase == "ally" and b.outcome == "" and not b.history.is_empty() and b.history.back() != ["end"]

func undo_order():
	if not can_undo():
		return
	var id = b.history.back()[0]
	if b.p.is_v2() and b.undo_snapshot():
		facings.clear()
		clear_selection()
		update_threat()
		if id in b.units:
			select(id)
		tell(b.name_of(id) + "의 명령을 되돌렸습니다.")
		return
	var previous_battle = Battle.new(pack)
	if not previous_battle.restore(b.history.slice(0, -1)):
		tell("이전 전투 상태를 복원할 수 없습니다.")
		return
	b = previous_battle
	facings.clear()
	clear_selection()
	update_threat()
	select(id)
	tell(b.name_of(id) + "의 명령을 되돌렸습니다.")

func end_turn():
	if motion != null or cutin_view.active() or not b.end_turn():
		return
	clear_selection()
	modal = ""
	sound.cue("enemy")
	next_step = 0.40
	update_threat()
	queue_redraw()

func _trigger_juice(power: float, duration: float, stop_sec: float, fcol: Color = Color.TRANSPARENT):
	if reduced:
		return
	shake_power = maxf(shake_power, power)
	shake_time = maxf(shake_time, duration)
	if not fast and DisplayServer.get_name() != "headless":
		hitstop = maxf(hitstop, stop_sec)
	if fcol.a > 0.01:
		flash_color = fcol
		flash_alpha = maxf(flash_alpha, fcol.a)

func _process(delta):
	clock_time += delta
	if notice != "" and clock_time > notice_until:
		notice = ""
		queue_redraw()
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		if shake_time <= 0.0:
			shake_offset = Vector2.ZERO
			shake_power = 0.0
		else:
			var amp = shake_power * (shake_time / 0.25)
			shake_offset = Vector2(sin(clock_time * 95.0) * amp, cos(clock_time * 117.0) * amp * 0.7)
		queue_redraw()
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - delta * 2.4)
		queue_redraw()
	if hitstop > 0.0:
		hitstop = maxf(0.0, hitstop - delta)
		return
	var dt = delta * (4.0 if fast else 1.0)
	if cutin_view.active():
		cutin_view.advance(dt)
		queue_redraw()
		return
	if motion != null:
		var cue = motion.advance(dt)
		if cue != "":
			sound.cue(cue)
		for imp in motion.just_impacted:
			var h = imp.hit
			if bool(h.get("miss", false)) or int(h.get("amount", 0)) > 0:
				continue
			var heavy = bool(h.get("crit", false)) or int(h.get("hp", 1)) == 0 or imp.element in ["fire", "water"] or imp.style == "cart"
			if heavy:
				var fcol = Color("ff6a2648") if imp.element == "fire" else (Color("66d4ff44") if imp.element == "water" else Color("fff0a846"))
				_trigger_juice(12.0, 0.26, 0.075, fcol)
			else:
				_trigger_juice(5.5, 0.14, 0.040)
		if motion.elapsed >= motion.duration:
			finish_order()
		else:
			queue_redraw()
		return
	if b == null or b.phase != "enemy" or b.outcome != "" or modal == "interaction":
		if b != null and not reduced and modal == "" and pack.rules().get("weather", false) and b.state.weather in ["rain", "storm"]:
			weather_redraw += delta
			if weather_redraw >= 0.055:
				weather_redraw = 0.0
				queue_redraw()
		return
	next_step -= dt
	if next_step > 0:
		return
	if not b.queue.is_empty():
		var view = Playback.new(b, b.queue.front())
		var order = b.enemy_step()
		if order[2].is_empty():
			return
		var cmd_kind = "wait"
		if order[1].begins_with("heal:"):
			cmd_kind = "heal"
		elif order[1] != "":
			cmd_kind = "attack"
		play_order(view, order[2], cmd_kind)
		return
	b.enemy_step()
	if b.phase == "ally":
		sound.cue("ally")
		if not archive.save(b, "auto"):
			tell("자동 저장에 실패했습니다.")
	finish_order()

func button_at(pos):
	for hit in buttons:
		if hit[0].has_point(pos):
			return hit[1]
	return ""

func _input(event):
	if editor != null:
		return
	if event is InputEventMouse:
		var old_button = button_at(mouse)
		var old_hover = hover
		mouse = event.position
		hover = tile_at(mouse)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = event.pressed and MAP_WINDOW.has_point(mouse) and modal == "" and motion == null and b.phase == "ally"
			return
		if modal == "" and motion == null and not cutin_view.active() and b.phase == "ally":
			if event is InputEventMouseMotion and panning:
				panning = bool(event.button_mask & MOUSE_BUTTON_MASK_MIDDLE)
				if panning:
					place_view(origin + event.relative)
					return
			if event is InputEventMouseButton and event.pressed and MAP_WINDOW.has_point(mouse):
				if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
					zoom_at(1.32 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.32, mouse)
					return
		if old_button != button_at(mouse) or (hover != old_hover and modal == "" and (pack.inside(hover) or pack.inside(old_hover))):
			queue_redraw()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			var win = get_window()
			win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if event.keycode == KEY_F and modal == "":
			click("fast")
			return
		if cutin_view.active():
			if event.keycode in [KEY_SPACE, KEY_ENTER]:
				cutin_view.skip()
				queue_redraw()
			return
		if motion != null:
			if event.keycode == KEY_SPACE:
				click("skip")
			return
		if b != null and b.phase == "enemy" and b.outcome == "":
			return
		if event.keycode == KEY_ESCAPE:
			cancel()
		elif modal == "home" and event.keycode == KEY_ENTER:
			click("new")
		elif modal in ["intro", "outro"] and event.keycode in [KEY_ENTER, KEY_SPACE]:
			click("next")
		elif modal == "":
			match event.keycode:
				KEY_Z:
					if event.ctrl_pressed:
						click("undo")
				KEY_SPACE: click("threat")
				KEY_G: click("heights")
				KEY_M: click("matchup")
				KEY_HOME: reset_view()
				KEY_LEFT: place_view(origin + Vector2.RIGHT * cell)
				KEY_RIGHT: place_view(origin + Vector2.LEFT * cell)
				KEY_UP: place_view(origin + Vector2.DOWN * cell)
				KEY_DOWN: place_view(origin + Vector2.UP * cell)
				KEY_TAB:
					var ids = b.remaining()
					if not ids.is_empty():
						select(ids[(ids.find(selected) + 1) % ids.size()])
						frame_tiles([b.units[selected].pos])
				KEY_ENTER:
					if action != "":
						click("confirm")
				KEY_W:
					if action == "" and dest != Pack.INVALID:
						click("wait")
		queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if cutin_view.active():
			if event.button_index == MOUSE_BUTTON_LEFT:
				cutin_view.skip()
				queue_redraw()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var key = button_at(mouse)
			if key != "":
				click(key)
				queue_redraw()
				return
			if modal == "" and b.phase == "ally" and motion == null:
				if minimap_rect.has_point(mouse) and minimap_step > 0.0:
					var mv = Vector2i(((mouse - minimap_rect.position) / minimap_step).floor())
					if pack.inside(mv):
						if cell <= fit_cell:
							zoom_at(1.4, point(mv))
						frame_tiles([mv])
						queue_redraw()
						return
				board_click(hover)
		elif event.button_index == MOUSE_BUTTON_RIGHT and b != null and (b.phase == "ally" or b.outcome != ""):
			cancel()
		queue_redraw()

func click(id):
	if (motion != null or (b != null and b.phase == "enemy" and b.outcome == "" and modal != "interaction")) and not id in ["fast", "skip"]:
		return
	if modal == "interaction" and id.begins_with("interact:"):
		var idx = int(id.trim_prefix("interact:"))
		b.resolve_interaction(idx)
		var new_cutins = b.state.pop_cutins()
		if not reduced and not new_cutins.is_empty():
			cutin_view.trigger(new_cutins)
		modal = ""
		if b.outcome != "":
			sound.stop_bgm()
			sound.cue("win" if b.outcome == "win" else "lose")
			if b.outcome == "win" and not archive.save(b, "auto"):
				tell("전투 결과 저장 실패")
			set_dialogue(b.outro() if b.outcome == "win" else [])
			modal = "outro" if not dialogue.is_empty() else "result"
		buttons.clear()
		queue_redraw()
		return
	if modal == "camp" and not id in ["menu", "deploy"]:
		if not camp_view.edit(self, id):
			tell("이 위치에는 배치할 수 없습니다.")
		elif not archive.save(b, "camp"):
			tell("군영 저장 실패")
		queue_redraw()
		return
	match id:
		"pilot":
			for entry in archive.catalog:
				if entry.error == "" and entry.pack.data.id == "jojo_pilot" and entry.start:
					start(entry.pack, true)
					sound.cue("ally")
					buttons.clear()
					queue_redraw()
					return
			tell("파일럿 팩을 찾을 수 없습니다.")
		"new":
			start(pack)
			sound.cue("ally")
		"home":
			start(archive.initial())
			modal = "home"
		"resume":
			continue_slots.clear()
			for slot in ["manual", "auto", "camp"]:
				continue_slots[slot] = archive.load_slot(pack, slot)
			modal = "resume"
		"return_home":
			if b.history.is_empty() or b.outcome != "":
				click("home")
			else:
				previous = modal
				modal = "return_home"
		"next":
			line += 1
			if line >= dialogue.size():
				cancel()
		"back": cancel()
		"menu": open_menu()
		"help", "reset", "matchup":
			terrain_guide = false
			previous = modal
			modal = id
		"guide": terrain_guide = not terrain_guide
		"restart": start(pack, pack.level > 1)
		"advance":
			var following = b.next_pack()
			if following:
				start(following, true)
			else:
				tell("다음 전투의 배치 정보를 확인하세요.")
		"deploy":
			start(pack)
			if not archive.save(b, "auto"):
				tell("출진 정보를 저장하지 못했습니다.")
		"heights": show_heights = not show_heights
		"threat":
			showing_threat = not showing_threat
			update_threat()
		"fast": fast = not fast
		"skip":
			if motion != null:
				sound.silence()
				finish_order()
		"reduced": reduced = not reduced
		"undo": undo_order()
		"sound":
			sound.enabled = not sound.enabled
			sound.silence()
			if not sound.enabled:
				sound.stop_bgm()
			else:
				sound.resume_bgm()
			sound.cue("pick")
		"wait":
			action = "wait"
			commit()
		"quick_attack":
			for tid in marked:
				if marked[tid] == "attack":
					target = tid
					action = "attack"
					sound.cue("pick")
					break
		"quick_heal":
			for tid in marked:
				if marked[tid] == "heal":
					target = tid
					action = "heal"
					sound.cue("pick")
					break
		"event", "skill", "potion":
			action = id
			if id == "skill":
				attack_area = b.attack_area(selected, dest, true)
		"confirm": commit()
		"end":
			if b.remaining().is_empty():
				end_turn()
			else:
				modal = "end"
		"finish": end_turn()
		"save":
			if archive.save(b, "manual"):
				modal = ""
				tell("현재 전투를 저장했습니다.")
			else:
				tell("저장할 수 없습니다.")
		"manual", "auto", "camp":
			var copy = archive.load_slot(pack, id)
			if copy == null:
				tell("이 팩 버전에 맞는 저장 기록이 없습니다.")
			else:
				pack = copy.p
				layout_board()
				b = copy
				clear_selection()
				motion = null
				cutin_view.clear()
				update_threat()
				modal = ""
				if id == "camp":
					camp_view.reset(self)
					modal = "camp"
				elif b.outcome == "win":
					set_dialogue(b.outro())
					modal = "outro" if not dialogue.is_empty() else "result"
				tell("제%d턴 기록을 불러왔습니다." % b.turn)
		"packs":
			if modal != "packs":
				list_return = modal
			archive.scan()
			page = 0
			modal = "packs"
		"editor":
			editor = preload("res://game/editor.gd").new()
			add_child(editor)
			editor.setup(self)
			editor.closed.connect(close_editor)
		"prevpage": page -= 1
		"nextpage": page += 1
		"folder":
			if OS.has_feature("web"):
				tell("웹 버전에서는 브라우저에 자동 저장됩니다.")
			else:
				OS.shell_open(archive.root)
		"switch":
			var chosen = archive.catalog[active_index].pack
			start(chosen, chosen.level > 1)
		"exit":
			if OS.has_feature("web"):
				tell("브라우저 탭을 닫아 종료할 수 있습니다.")
			else:
				get_tree().quit()
		_:
			if id.begins_with("skill:"):
				target = id.trim_prefix("skill:")
				action = "skill"
				attack_area = b.attack_area(selected, dest, true, target)
			elif id.begins_with("level"):
				active_index = int(id.substr(5))
				if b == null or b.history.is_empty() or b.outcome != "":
					var data = archive.catalog[active_index].pack
					start(data, data.level > 1)
				else:
					previous = "packs"
					modal = "switch"
	buttons.clear()
	queue_redraw()

func close_editor(id):
	editor.queue_free()
	editor = null
	if id != "":
		if id.begins_with("test:"):
			var test_pack = Pack.new()
			var folder_id = id.trim_prefix("test:")
			var p_path = archive.root.path_join(folder_id).path_join("pack.json")
			if test_pack.read(p_path) == "":
				archive.scan()
				start(test_pack)
				tell("공방 테스트 출진 · " + test_pack.battle.name)
				queue_redraw()
				return
		list_return = modal
		archive.scan()
		page = 0
		for i in archive.catalog.size():
			var entry = archive.catalog[i]
			if entry.error == "" and entry.pack.data.id == id and entry.start:
				page = int(i / 5.0)
				break
		modal = "packs"
		tell(id + " 저장 완료 · 목록에서 새 팩을 선택하세요.")
	queue_redraw()

func _draw():
	buttons.clear()
	if modal == "home":
		draw_home()
		return
	if modal == "resume" or (modal == "packs" and list_return == "home"):
		draw_home()
	elif b != null:
		draw_board()
		if cell > fit_cell:
			box(1028, 87, 412, 764, Color("1c222a"))
		hud.draw_header(self)
		hud.draw_sidebar(self)
		hud.draw_status(self)
		draw_inline_menu()
	if modal != "":
		buttons.clear()
		draw_overlay()
	if cutin_view.active():
		cutin_view.draw(self)
	if notice != "":
		panel(386, 24, 666, 54, PANEL, GOLD, false)
		txt(notice, 396, 58, 19, PAPER, 646, 1, bold)

func draw_home():
	# Classic 1998 Win98/KOEI dark slate beveled title screen.
	draw_rect(Rect2(0, 0, 1440, 900), Color("141920"))
	for i in range(0, 900, 4):
		draw_line(Vector2(0, i), Vector2(1440, i), Color("0c101466"), 1.0)
	panel(44, 40, 1352, 820, PANEL, GOLD, true)
	panel(64, 60, 1312, 780, PANEL_ALT, BRONZE, false)
	# Vertical classical calligraphy watermark on the right
	txt("三", 1090, 260, 132, Color("242c36"), 180, 1, title)
	txt("國", 1090, 410, 132, Color("242c36"), 180, 1, title)
	txt("志", 1090, 560, 132, Color("242c36"), 180, 1, title)
	txt("沈着傳", 980, 690, 62, Color("2e3845"), 360, 1, title)
	# Imperial crimson seal + title block
	panel(114, 128, 72, 72, Color("8c271d"), GOLD, false)
	txt("魏", 114, 181, 46, PAPER, 72, 1, title)
	txt("三  國  志  ·  1998  고 전  오 마 쥬", 210, 178, 22, GOLD, 540, 0, title)
	txt("삼국지 침착전", 112, 304, 82, INK, 680, 0, title)
	txt("삼국지 침착전", 108, 300, 82, PAPER, 680, 0, title)
	box(112, 326, 520, 2, GOLD)
	txt("전장의 안개  ·  양군 ZoC  ·  병종 상성  ·  설전과 일기토", 112, 362, 19, MUTED, 640, 0, title)
	var options = [
		["pilot", "침착전 출진  ·  복양 전투"],
		["new", "1장 체험  ·  비어 있는 군기"],
		["resume", "이어하기"],
		["packs", "시나리오 선택"],
		["editor", "시나리오 공방"],
		["exit", "게임 종료"]
	]
	for i in options.size():
		button(options[i][0], options[i][1], 114, 404 + i * 62, 436, 52, i == 0)
	txt("후한 말 난세를 배경으로 한 정통 전술 SRPG", 114, 808, 17, MUTED)
	txt("F11 전체 화면   ·   v0.5", 980, 808, 17, MUTED, 350, 2)

func _ending_summary() -> Array:
	var endings = pack.battle.get("endings", [])
	if endings is Array and not endings.is_empty():
		for entry in endings:
			var ok = true
			if entry.has("ifFlag") and not b.flags.get(entry.ifFlag, false):
				ok = false
			if entry.has("minAlignment") and pack.campaign.alignment < int(entry.minAlignment):
				ok = false
			if entry.has("maxAlignment") and pack.campaign.alignment > int(entry.maxAlignment):
				ok = false
			if ok:
				return [str(entry.get("title", "이야기 완결")), str(entry.get("letter", ""))]
	if pack.battle.id == "banner":
		var ending = "유랑군의 길" if b.flags.get("escaped", false) else "청하진의 수비대"
		var letter = "담소의 편지   ·   " + ("그날의 봉화가 우리를 이어 주었지요." if b.flags.get("beacon_lit", false) else "한발 늦었지만 이 길을 함께해 기쁩니다.")
		return ["제1장 완결  ·  " + ending, letter]
	return ["이야기 완결", ""]

func draw_overlay():
	if modal == "camp":
		camp_view.draw(self)
		return
	if modal in ["intro", "outro"]:
		dialogue_view.draw_dialogue(self)
		return
	if modal == "interaction":
		dialogue_view.draw_interaction(self)
		return
	box(0, 0, 1440, 900, Color("0b0806c8"))
	panel(360, 164, 720, 572, PANEL, GOLD, true)
	var heading = {"menu": "군령", "help": "전투 안내", "matchup": "병종 상성 · 지형/날씨 표", "packs": "시나리오 선택", "result": "전투 결과", "end": "아군 차례 종료", "reset": "전투 재시작", "switch": "시나리오 변경"}.get(modal, "")
	if modal in ["resume", "return_home"]:
		heading = "이어하기" if modal == "resume" else "처음으로"
	txt(heading, 410, 236, 33, GOLD, 620, 1, title)
	box(420, 265, 600, 1, BRONZE)
	match modal:
		"resume":
			var i = 0
			for key in continue_slots:
				var copy = continue_slots[key]
				var kind = {"manual": "수동 저장", "auto": "자동 저장", "camp": "군영"}[key]
				var label = "기록 없음" if not copy else "%s   ·   제%d턴" % [copy.p.battle.name, copy.turn]
				if copy and copy.outcome == "win":
					label = copy.p.battle.name + "   ·   승리"
				if copy and copy.p.digest != pack.digest:
					label += "   ·   이전 지형"
				button(key, kind + "      " + label, 420, 298 + 85 * i, 600, 66, false, copy == null)
				i += 1
			paragraph("기본 팩의 저장 기록입니다. 직접 만든 팩은 시나리오를 선택한 뒤 메뉴에서 불러오세요.", 424, 594, 584, 18, MUTED)
			button("back", "돌아가기", 420, 656, 600, 49, true)
		"menu":
			button("back", "돌아가기", 425, 297, 284, 55, true)
			button("camp", "최근 군영 불러오기", 730, 297, 285, 55)
			button("save", "전투 저장", 425, 369, 284, 52, false, b.outcome != "" or menu_return in ["intro", "camp"])
			button("manual", "저장 불러오기", 730, 369, 285, 52)
			button("auto", "자동 저장 불러오기", 425, 438, 284, 52)
			button("reset", "다시 시작", 730, 438, 285, 52)
			button("packs", "시나리오 선택", 425, 507, 284, 52)
			button("help", "전투 안내", 730, 507, 285, 52)
			button("sound", "효과음 켜짐" if sound.enabled else "효과음 꺼짐", 425, 586, 284, 53)
			button("return_home", "처음으로", 730, 586, 285, 53)
			button("reduced", "전투 연출  ·  생략" if reduced else "전투 연출  ·  재생", 425, 657, 284, 48)
			button("editor", "시나리오 공방", 730, 657, 285, 48)
		"help":
			var list = ["아군을 고르고 적을 바로 누르거나 이동할 칸부터 선택하세요.", "공격할 적이나 치료할 아군을 누른 뒤 예상 결과를 확인하세요.", "창병 → 기병 → 궁병 → 창병 순으로 공격에 +3을 얻습니다.", "휠로 확대하고 휠 드래그로 이동합니다. Home은 전체 보기입니다.", "궁병은 거리 2~3, 창병과 기병은 거리 1에서 공격합니다.", "살아남은 상대는 사거리 안에서 절반의 피해로 반격합니다.", hud.goal_text(self), "패배 조건  ·  " + ", ".join(pack.battle.loseOnDeath.map(b.name_of)) + " 철수 또는 시간 초과"]
			if pack.battle.win.get("type") == "defend":
				list[5] = "적이 창고를 점유한 채 차례를 마치면 그 창고가 소실됩니다."
				list[7] = "두 창고를 잃거나 지휘관이 철수하면 패배합니다."
			elif pack.battle.win.get("type") == "choice":
				list[5] = "주민 세 부대를 모두 남쪽 탈출구로 보내도 승리합니다."
			if terrain_guide:
				list = ["G로 높이와 절벽을 표시합니다. 빈 칸에 마우스를 올려 보세요.",
					"한 단 오르막은 이동력 1을 더 씁니다. 경사로는 추가 비용이 없습니다.",
					"높이 차 2 이상은 절벽입니다. 이동·근접 공격·ZoC가 막힙니다.",
					"기본 공격은 고지에서 +2, 아래에서 위로 공격하면 −2입니다.",
					"높은 곳에서 아래를 조준하면 원거리 기본 사거리가 1 늘어납니다.",
					"초원은 기병 공격 +2, 숲은 전 병종 방어 +2입니다.",
					"성벽과 산은 시야를 막습니다. 양군 ZoC는 적 인접 시 이동을 멈춥니다.",
					"F 속도 전환  ·  Space 동작 생략/위협  ·  Ctrl+Z 한 수 취소"]
			for i in list.size():
				txt(list[i], 405, 308 + i * 41, 18, PAPER, 633)
			button("guide", "기본 조작" if terrain_guide else "지형 · ZoC · 고저차", 400, 647, 210, 51)
			button("matchup", "상성 · 날씨표", 622, 647, 196, 51)
			button("back", "돌아가기", 830, 647, 210, 51, true)
		"matchup":
			var rows = [
				["보병 (창/중보병)", "유리: 기병 125% · 궁병 120%", "불리: 책사 85%"],
				["기병 (기병/중기병)", "유리: 책사 135% · 궁병 130% · 풍수 125%", "불리: 보병 85%"],
				["궁병 (궁/연노/궁기)", "유리: 산적 125% · 책사 120% · 기병 115%", "불리: 보병 85%"],
				["책사 (화/수/허보)", "유리: 보병 135% · 산적 120%", "불리: 기병 80%"],
				["수병 (강·여울 특화)", "유리: 기병 120% · 보병 110%", "비 올 때: 공·방+20% · 이동+1"],
				["포차 / 무도가", "포차: 사거리3~4 범위포격(이동후 불가)", "무도가: 8방향 · 연격"],
				["거점 지형 조건", "병영 방어+10%/회복15% · 보루 +20%/15%", "성문 +15%/10% · 숲 +10%/기습"],
				["전장의 안개 · ZoC", "시야: 기병5 · 궁/군주4 · 보/수병3 (고지+1)", "단축키 M: 상성표 열기"]
			]
			for i in rows.size():
				var ry = 298 + i * 42
				txt(rows[i][0], 396, ry, 16, GOLD, 160, 0, bold)
				txt(rows[i][1], 562, ry, 15, PAPER, 285)
				txt(rows[i][2], 852, ry, 15, JADE if i >= 4 else RED, 196)
			button("back", "돌아가기", 420, 650, 600, 49, true)
		"result":
			var won = b.outcome == "win"
			txt("승리" if won else "패배", 412, 357, 55, GOLD if won else RED, 615, 1, title)
			txt("제%d턴  ·  %s" % [b.turn, pack.battle.name], 413, 415, 23, PAPER, 614, 1)
			var advance = won and pack.battle.get("next") != null
			var summary = _ending_summary()
			var message = "부대 성장  ·  다음 전투 준비" if advance else summary[0]
			txt(message if won else b.outcome, 415, 472, 22, PAPER, 610, 1)
			if won and not advance and not summary[1].is_empty():
				txt(summary[1], 414, 523, 19, JADE, 612, 1)
			button("advance" if advance else "restart", "군영으로   ›" if advance else "다시 출진", 425, 625, 281, 60, true)
			button("menu", "메뉴", 732, 625, 283, 60)
		"packs":
			for i in range(page * 5, mini(page * 5 + 5, archive.catalog.size())):
				var entry = archive.catalog[i]
				var y = 285 + (i % 5) * 58
				button("level" + str(i), entry.name if entry.error == "" else entry.name + " · " + entry.error, 400, y, 640, 49, false, entry.error != "")
			button("prevpage", "이전", 400, 588, 102, 43, false, page == 0)
			button("nextpage", "다음", 516, 588, 102, 43, false, (page + 1) * 5 >= archive.catalog.size())
			button("folder", "팩 폴더 열기", 631, 588, 198)
			button("packs", "새로고침", 843, 588, 197)
			button("back" if b != null else "exit", "돌아가기" if b != null else "종료", 400, 652, 640, 49, true)
		_:
			var msg = "%d개 부대가 아직 행동하지 않았습니다." % b.remaining().size() if modal == "end" else "저장하지 않은 전투 진행 상황이 사라집니다."
			txt(msg, 404, 424, 24, PAPER, 632, 1)
			button("back", "취소", 423, 592, 275, 62)
			button({"end": "finish", "reset": "restart", "switch": "switch", "return_home": "home"}[modal], "확인", 741, 592, 275, 62, true)
