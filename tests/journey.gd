extends "campaign.gd"
var ui

func _initialize():
	call_deferred("run")

func launch():
	ui=load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.archive.save_prefix="journey_test_"
	ui.sound.enabled=false
	await process_frame
	await process_frame

func press(position):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=position
	e.pressed=true
	ui._input(e)
	await process_frame
	await process_frame

func button(key):
	for hit in ui.buttons:
		if hit[1]==key:
			await press(hit[0].get_center())
			return
	check(false,["missing",key,ui.modal,ui.action,ui.b.turn])
	quit(1)

func replay(commands):
	await button("back")
	for cmd in commands:
		if cmd==["end"]:
			await button("end")
			if ui.modal=="end":
				await button("finish")
			for i in 80:
				if ui.motion==null and (ui.b.phase!="enemy" or ui.b.outcome!=""):
					break
				ui._process(1)
			await process_frame
			await process_frame
		else:
			var id=cmd[0]
			await press(ui.point(ui.b.units[id].pos))
			await press(ui.point(Pack.coord(cmd[1])))
			if cmd[2] in ["attack","heal"]:
				await press(ui.point(Pack.coord(cmd[1]) if cmd[3]==id else ui.b.units[cmd[3]].pos))
			else:
				await button(cmd[2])
			if cmd[2]!="wait":
				await button("confirm")
			for i in 6:
				if ui.motion==null:
					break
				ui._process(1)
			await process_frame
			await process_frame
			check(ui.motion==null,"order fully displayed")
		check(ui.b.history.back()==cmd,["order",cmd])
		if failures:
			quit(1)
			return
	check(ui.b.outcome=="win" and ui.modal=="outro","dialogue")
	await button("back")
	check(ui.modal=="result","results")

func run():
	archive.save_prefix="journey_planner_"
	check(base.read("res://packs/river/pack.json")=="","pack read")
	var second=crossing(true)
	await launch()
	await button("new")
	await replay(crossing_history)
	await button("advance")
	check(ui.modal=="camp" and ui.pack.level==2 and "guide" in ui.b.units,"first camp")
	await button("arrange")
	await button("officer:rider")
	check(ui.pack.battle.allies.leader=="D7","reposition")
	await button("arrange")
	await button("officer:rider")
	await button("gear:mirror")
	await button("officer:archer")
	await button("gear:boots")
	var gear=ui.pack.loadout.gear.duplicate()
	check(gear=={"archer":"boots","leader":"mirror"},"equipped")
	ui.queue_free()
	await process_frame
	await launch()
	await button("resume")
	await button("camp")
	check(ui.modal=="camp" and ui.pack.loadout.gear==gear,"camp loaded after restart")
	var defense=Battle.new(second.instance("granary",ui.pack.loadout))
	complete(defense,false)
	await button("deploy")
	await replay(defense.history)
	await button("advance")
	check(ui.b.potions==1 and ui.pack.level==3,"reward")
	for id in ui.pack.officers():
		await button("officer:"+id)
		await button("job:offense")
	await button("officer:rider")
	await button("gear:seal")
	check(ui.pack.stats("rider").atk==21,"promoted")
	var last=Battle.new(ui.pack)
	complete(last,true)
	await button("deploy")
	await replay(last.history)
	check(ui.b.flags.get("escaped",false),"refugee ending")
	await button("menu")
	await button("return_home")
	check(ui.modal=="home","return home")
	await button("resume")
	await button("auto")
	check(ui.modal=="outro" and ui.b.flags.get("escaped",false),"saved conclusion")
	print("Journey: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
