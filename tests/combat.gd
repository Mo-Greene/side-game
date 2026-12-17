extends SceneTree
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
var checks = 0
var failed = 0
var ui
var original

func _initialize():
	call_deferred("run")

func check(test,label):
	checks+=1
	if not test:
		failed+=1
		printerr("FAIL ",label)

func fresh(stage="crossing"):
	ui.fast=false
	ui.reduced=false
	ui.start(original.instance(stage,{"gear":{},"jobs":{},"order":[],"flags":{"both_stores":true}}))
	if ui.modal=="intro":
		ui.cancel()

func tile(label):
	ui.board_click(Pack.coord(label))

func key(code,ctrl=false):
	var event = InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.pressed = true
	ui._input(event)

func strike():
	tile("D5")
	tile("F5")
	ui.click("confirm")

func advance_to(t):
	ui._process(t-ui.motion.elapsed)

func test_order():
	fresh()
	tile("F5")
	check(ui.inspect_id=="guard" and ui.inspected_threat.size()==2 and Pack.coord("F4") not in ui.inspected_threat,"hold excludes river cells")
	check(Pack.coord("E5") in ui.inspected_threat and Pack.coord("D5") not in ui.inspected_threat,"hold area")
	tile("D5")
	check(ui.selected=="leader" and ui.inspected_threat.is_empty(),"switch to ally")
	tile("F5")
	check(ui.dest==Pack.coord("E5") and ui.target=="guard" and ui.direct_order,"quick preview")
	check(ui.b.units.leader.pos==Pack.coord("D5") and ui.b.history.is_empty(),"no preview teleport")
	key(KEY_ESCAPE)
	check(ui.selected=="leader" and ui.dest==Pack.INVALID and ui.action=="","cancel suggestion")
	tile("E5")
	tile("F5")
	key(KEY_ESCAPE)
	check(ui.dest==Pack.coord("E5") and ui.selected=="leader","manual cancel keeps tile")
	tile("F5")
	key(KEY_ENTER)
	var m = ui.motion
	check(m!=null and m.exchanges.size()==2 and ui.modal=="","two beats")
	check(m.path==[Pack.coord("D5"),Pack.coord("E5")],"same route as preview")
	var first=m.exchanges[0]
	var back=m.exchanges[1]
	check(first.start>m.walk and back.start>first.impact+0.25,"move before action, pause before response")
	check(m.logbook.size()==1 and ui.b.logbook.size()==3,"log stays in sequence")
	check(m.units.guard.hp==34 and m.units.leader.hp==34,"HP before travel")
	ui.click("confirm")
	ui.click("end")
	ui.click("menu")
	ui.click("save")
	tile("C4")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	check(ui.selected=="" and ui.modal=="" and ui.b.history.size()==1 and ui.motion==m,"lock reentry")
	advance_to(m.walk*0.5)
	check(m.walking() and m.moving_position().x>3 and m.moving_position().x<4,"move between tiles")
	check(m.pose("leader").key in ["stride","push"],"steps")
	advance_to(first.release-0.04)
	check(m.pose("leader").key=="ready" and m.units.leader.pos==Pack.coord("E5"),"wind-up")
	advance_to(first.impact-0.001)
	check(m.units.guard.hp==34 and m.pose("leader").key=="strike","no pre-hit damage")
	advance_to(first.impact+0.051)
	check(m.units.guard.hp==27 and m.units.leader.hp==34,"first hit only")
	check(m.pose("guard").key=="hurt" and m.pose("guard").offset.x>0,"recoil away")
	advance_to(back.release)
	check(m.focus()=="guard" and m.active.counter and m.units.leader.hp==34,"counter wind-up")
	advance_to(back.impact+0.01)
	check(m.units.leader.hp==31 and m.impacts.size()==2,"separate counter")
	ui._process(1)
	check(ui.motion==null and ui.b.history.size()==1 and ui.b.units.leader.used,"commit once")

func test_lethal():
	fresh()
	ui.b.units.guard.hp=2
	strike()
	check("guard" not in ui.b.units and ui.motion.units.guard.hp==2,"lethal victim retained")
	check(ui.motion.exchanges.size()==1,"no posthumous counter")
	var impact=ui.motion.active.impact
	advance_to(impact+0.17)
	check(ui.motion.units.guard.hp==0 and ui.motion.pose("guard").alpha<1,"defeat fade")
	advance_to(impact+0.35)
	check("guard" not in ui.motion.units and ui.motion.impacts.guard.pos==Pack.coord("F5"),"number retained after fade")
	key(KEY_SPACE)
	check(ui.motion==null and ui.b.units.leader.hp==34,"skip finishes lethal attack")
	fresh()
	ui.b.units.leader.hp=2
	strike()
	var back=ui.motion.exchanges[1]
	check(ui.b.outcome!="" and ui.modal=="" and "leader" in ui.motion.units,"loss not shown early")
	advance_to(back.impact+0.01)
	check(ui.motion.units.leader.hp==0 and ui.modal=="","loss waits for hit")
	ui._process(1)
	check(ui.modal=="result" and "leader" not in ui.b.units,"delayed loss")
	fresh()
	ui.b.units.grain.pos=Pack.coord("K5")
	tile("K5")
	tile("L5")
	key(KEY_W)
	check(ui.b.outcome=="win" and ui.modal=="" and ui.motion.walking(),"win waits for cart")
	key(KEY_SPACE)
	check(ui.modal=="outro" and ui.motion==null,"skip to victory")

func test_bow_and_aid():
	fresh()
	tile("C4")
	tile("F5")
	check(ui.dest==Pack.coord("D4") and ui.action=="attack","cheapest bow approach")
	ui.click("confirm")
	var ex=ui.motion.active
	check(ex.style=="bow" and ex.impact-ex.release>=0.2,"flight time")
	advance_to(ex.release+0.08)
	check(ui.motion.units.guard.hp==34 and ui.motion.exchanges.size()==1,"arrow before contact")
	advance_to(ex.impact+0.05)
	check(ui.motion.units.guard.hp==25,"arrow at contact")
	ui.click("skip")
	ui.b.units.leader.hp=31
	ui.b.units.grain.hp=17
	tile("C6")
	check("grain" not in ui.approaches,"cart not healable")
	tile("D5")
	check(ui.action=="heal" and ui.dest==Pack.coord("C6"),"quick aid stays")
	ui.click("confirm")
	check(ui.motion.active.style=="heal" and ui.motion.units.leader.hp==31,"healing before pulse")
	advance_to(ui.motion.active.impact+0.05)
	check(ui.motion.units.leader.hp==34 and ui.motion.impacts.leader.hit.amount==3,"healing clamped")
	check(ui.b.units.healer.heals==2,"one heal consumed")
	ui.click("skip")
	fresh()
	ui.b.units.healer.hp=11
	tile("C6")
	tile("D6")
	tile("D6")
	ui.click("confirm")
	check(ui.motion.units.healer.hp==11 and ui.motion.active.to==Pack.coord("D6"),"self aid follows movement")
	ui._process(3)
	check(ui.b.units.healer.hp==21,"self aid result")

func test_skills():
	fresh("granary")
	ui.b.units.guard.pos=Pack.coord("D4")
	ui.b.units.scout.pos=Pack.coord("E4")
	ui.b.units.guard.hp=6
	ui.select("archer")
	tile("C4")
	ui.click("skill")
	ui.click("confirm")
	var m=ui.motion
	check(m.exchanges.size()==1 and m.active.hits.size()==2,"volley simultaneous")
	advance_to(m.active.impact-0.005)
	check(m.units.guard.hp==6 and m.impacts.is_empty(),"volley delayed")
	advance_to(m.active.impact+0.01)
	check(m.impacts.size()==2 and m.units.guard.hp==0 and m.units.scout.hp==21,"volley targets")
	ui.click("skip")
	check(ui.b.techniques==["archer"] and ui.b.skill_targets("archer",Pack.coord("C4")).is_empty(),"once per battle")
	ui.b.units.healer.hp=12
	ui.b.units.archer.hp=23
	ui.select("healer")
	tile("C6")
	ui.click("skill")
	ui.click("confirm")
	m=ui.motion
	check(m.active.hits.size()==2 and m.active.style=="heal","area aid plus caster")
	advance_to(m.active.impact+0.03)
	check(m.impacts.healer.hit.amount==12 and m.impacts.archer.hit.amount==3,"individual recovery caps")
	ui.click("skip")
	ui.b.units.leader.hp-=4
	ui.select("leader")
	tile("D3")
	ui.click("potion")
	ui.click("confirm")
	check(ui.motion.active.hits[0].amount==4 and ui.b.potions==0,"potion capped and spent")
	ui.click("skip")

func test_modes():
	var outcomes=[]
	for mode in ["normal","speed","skip","reduced"]:
		fresh()
		ui.reduced=mode=="reduced"
		strike()
		if mode=="speed":
			key(KEY_F)
			ui._process(0.05)
			check(ui.fast and is_equal_approx(ui.motion.elapsed,0.2),"speed switches during motion")
		elif mode=="skip":
			key(KEY_SPACE)
		elif mode=="reduced":
			check(ui.motion==null,"no animated frames in reduced mode")
		if ui.motion!=null:
			ui._process(4)
		ui.end_turn()
		ui._process(0.6)
		if not ui.reduced:
			check(ui.motion.actor=="guard" and ui.motion.active.counter==false,"enemy first action")
			var size_before=ui.b.queue.size()
			ui._process(0.01)
			check(ui.b.queue.size()==size_before,"no overlapping enemy orders")
		for i in 48:
			if ui.b.phase=="ally":
				break
			if mode=="skip" and ui.motion!=null:
				key(KEY_SPACE)
			ui._process(0.3)
		check(ui.b.turn==2 and ui.b.phase=="ally" and ui.motion==null,"enemy completed "+mode)
		outcomes.append([ui.b.units.duplicate(true),ui.b.history.duplicate(true),ui.b.logbook.duplicate()])
	check(outcomes.all(func(v):return v==outcomes[0]),"speed independent states")
	fresh("granary")
	var first=ui.b.plan("guard")
	ui.end_turn()
	ui._process(0.6)
	check(ui.motion.path==first[2] and ui.motion.path.back()==first[0],"same enemy route and decision")
	check(ui.motion.walking() and ui.motion.units.guard.pos==Pack.coord("I2"),"enemy at origin during move")

func settle():
	if ui.motion!=null:
		ui.click("skip")
	ui.end_turn()
	for step in 48:
		if ui.b.phase=="ally" and not ui.motion:
			break
		ui._process(2.0)

func test_undo():
	fresh()
	check(not ui.can_undo(),"closed at start")
	var initial = ui.b.units.duplicate(true)
	strike()
	key(KEY_Z,true)
	check(ui.motion!=null and ui.b.history.size()==1,"cannot rewind mid-strike")
	ui.click("skip")
	check(ui.can_undo(),"undo available after attack")
	key(KEY_Z,true)
	check(ui.b.units==initial and ui.b.history.is_empty() and ui.selected=="leader","attack and counter reverted")
	ui.select("rider")
	tile("G2")
	ui.click("wait")
	settle()
	check(not ui.can_undo() and ui.b.turn==2,"cannot undo across enemy turn")
	ui.select("rider")
	tile("H2")
	ui.click("event")
	ui.click("confirm")
	ui.click("skip")
	check(ui.b.pending.size()==1 and ui.b.flags.beacon_lit,"event fired")
	ui.click("undo")
	check(ui.b.pending.is_empty() and ui.b.fired.is_empty() and not ui.b.flags.has("beacon_lit"),"reinforcement and flag reverted")
	check(ui.b.turn==2 and ui.b.units.rider.pos==Pack.coord("G2"),"turn restored")
	fresh("banner")
	ui.select("archer")
	tile("E4")
	ui.click("skill")
	ui.click("confirm")
	ui.click("skip")
	check(ui.b.techniques==["archer"],"skill spent")
	ui.click("undo")
	check(ui.b.techniques.is_empty() and ui.b.units.guard.hp==34,"skill charge and victims restored")
	ui.select("leader")
	tile("F5")
	tile("G5")
	ui.click("confirm")
	settle()
	var prior = ui.b.units.duplicate(true)
	ui.select("leader")
	tile("F5")
	ui.click("potion")
	ui.click("confirm")
	ui.click("skip")
	check(ui.b.potions==0,"item spent")
	ui.click("undo")
	check(ui.b.potions==1 and ui.b.units==prior,"item and HP restored after enemy turn")
	fresh("granary")
	var snapshot=ui.b.units.duplicate(true)
	ui.select("guard")
	check(ui.inspected_order==ui.b.plan("guard") and ui.inspected_order[2].size()>1,"enemy route preview")
	check(ui.b.history.is_empty() and ui.b.units==snapshot,"inspection leaves rules untouched")

func test_legacy_save():
	var legacy = Pack.new()
	check(legacy.read(ui.archive.LEGACY)=="","original 0.3 geometry")
	var slot = ui.archive.file_for(legacy,"legacy")
	var raw = FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("legacy-03.json"))
	var record = FileAccess.open(slot,FileAccess.WRITE)
	record.store_string(raw)
	record.close()
	var loaded = ui.archive.load_slot(original,"legacy")
	check(loaded!=null,"0.3 save digest and replay")
	if loaded!=null:
		check(loaded.p.digest==legacy.digest and not loaded.p.field.layered,"legacy record uses original terrain")
		check(loaded.p.battle.id=="banner" and loaded.turn==4 and loaded.outcome=="win","0.3 win preserved")
		check(loaded.evacuated.size()==3 and loaded.flags.get("escaped",false) and loaded.flags.get("both_stores",false),"0.3 progress preserved")
		check(loaded.history==JSON.parse_string(raw).history,"0.3 transcript unchanged")

func run():
	ui=load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.set_process(false)
	ui.sound.enabled=false
	ui.archive.save_prefix="combat_test_"
	original=ui.pack
	await process_frame
	test_legacy_save()
	test_order()
	test_lethal()
	test_bow_and_aid()
	test_skills()
	test_undo()
	test_modes()
	await process_frame
	await process_frame
	var before=ui.ground_draws
	for i in 12:
		ui._process(0.018)
		await process_frame
	check(ui.ground_draws==before and before>0,"static board retained while moving")
	print("Combat: ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
