extends SceneTree
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
var p = Pack.new()
var b
var count = 0
var failed = 0

func check(ok, msg):
	count += 1
	if not ok:
		failed += 1
		printerr("FAIL ",msg)

func do_move(id, pos, action="wait", target=""):
	check(b.act(id,Pack.coord(pos),action,target),[id,pos,action,target,b.turn])

func finish():
	check(b.end_turn(),"end")
	while b.outcome == "" and b.phase == "enemy":
		b.enemy_step()

func run_path(lit):
	b = Battle.new(p)
	do_move("archer","E4","attack","guard")
	do_move("leader","E5","attack","guard")
	do_move("grain","C5")
	do_move("rider","G2")
	check(b.units.guard.hp == 18 and b.units.leader.hp == 31,"first attacks")
	finish()
	check(b.units.guard.hp == 15 and b.units.leader.hp == 24,"first counter")
	do_move("archer","E4","attack","guard")
	do_move("leader","E5","attack","guard")
	do_move("grain","D5")
	do_move("rider","H2","event" if lit else "wait")
	var copy = Battle.new(p)
	check(copy.restore(JSON.parse_string(JSON.stringify(b.history))),"restore")
	check(copy.units == b.units and copy.pending == b.pending and copy.flags == b.flags,"save equality")
	b = copy
	finish()
	check(b.units.has("raider") == lit,"reinforcement")
	do_move("leader","H5","attack","hunter")
	do_move("grain","G5")
	do_move("healer","E5")
	do_move("rider","I4","attack","hunter")
	finish()
	do_move("leader","H6")
	do_move("grain","J5")
	if lit:
		do_move("healer","E5","heal","healer")
	finish()
	check(b.outcome == "" and b.turn == 5,"no early victory")
	do_move("grain","L5")
	check(b.outcome == "win","win")
	check(b.units.grain.hp == (14 if lit else 26) and b.units.healer.hp == (8 if lit else 22),"ending hp")
	check(b.outro()[0][0] == ("rider" if lit else "archer"),"outro")
	print("Beacon ",lit,"  turn ",b.turn,"  cart ",b.units.grain.hp,"  healer ",b.units.healer.hp,"  ",b.outcome)

func _initialize():
	var error = p.read("res://packs/river/pack.json")
	check(error == "",error)
	if error != "":
		quit(1)
		return
	for key in ["row","kind","overlap","blocked","dialog","event"]:
		var d = p.data.duplicate(true)
		var level = d.battles[0]
		match key:
			"row": level.map[0] = "."
			"kind": d.actors.leader["class"] = "bad"
			"overlap": level.allies.leader = "C4"
			"blocked":
				level.map[4] = ".....~......"
				level.enemies[0].at = "G5"
			"dialog": level.intro[0][0] = "missing"
			"event": level.events[0].effects[0].op = "unknown"
		check(Pack.new().validate(d) != "",key)
	check(Pack.label(Pack.coord("L5")) == "L5" and Pack.coord("A1") == Vector2i.ZERO,"coords")
	b = Battle.new(p)
	check(b.paths("rider").costs.get(Pack.coord("G2")) == 5 and not b.paths("rider").costs.has(Pack.coord("H2")),"ford")
	check(not p.cost("grain",Pack.coord("F2")),"cart ford")
	check(not b.act("grain",Pack.coord("C5"),"attack","guard") and b.history.is_empty(),"invalid action")
	check(b.damage("archer","guard",Pack.coord("D3")) == 7,"forest")
	for i in [1,2,3,4]:
		check(b.reaches("archer",Vector2i(0,4),Vector2i(i,4)) == (i in [2,3]),"bow range on open road")
	check(not b.reaches("archer",Vector2i.ZERO,Vector2i(2,0)),"cannot attack from void")
	run_path(false)
	run_path(true)
	b = Battle.new(p)
	b.units.grain.pos = Pack.coord("K5")
	b.turn = 8
	do_move("grain","L5")
	check(b.outcome == "win","deadline")
	b = Battle.new(p)
	for i in 8:
		finish()
	check(b.outcome != "" and b.outcome != "win","timeout")
	b = Battle.new(p)
	b.units.leader.hp = 1
	do_move("leader","E5","attack","guard")
	check(b.outcome != "" and not b.units.has("leader"),"death by counter")
	b = Battle.new(p)
	b.pending.append(p.battle.events[0].effects[1])
	b.units.grain.pos = Pack.coord("A5")
	b.units.healer.pos = Pack.coord("A4")
	b.units.leader.pos = Pack.coord("A6")
	finish()
	check(b.pending.size() == 1,"delayed")
	do_move("healer","B4")
	check(b.end_turn() and b.units.raider.pos == Pack.coord("A4"),"fallback")
	print(count," checks, ",failed," failures")
	quit(1 if failed else 0)
