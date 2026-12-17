extends SceneTree

const Pack = preload("res://game/pack.gd")
var ui
var count = 0
var failed = 0

func check(value,label):
	count += 1
	if not value:
		printerr("FAIL ",label)
		failed += 1

func _initialize():
	call_deferred("run")

func press(pos,button=MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.position = pos
	e.button_index = button
	e.pressed = true
	ui._input(e)
	await process_frame
	await process_frame

func click(key):
	for hit in ui.buttons:
		if hit[1] == key:
			await press(hit[0].get_center())
			return
	check(false,"missing button "+key+" state "+ui.modal+" "+ui.action)

func tile(at):
	await press(ui.point(Pack.coord(at)))

func order(id,at,target=""):
	if not id in ui.b.units:
		check(false,"missing "+id)
		return
	await press(ui.point(ui.b.units[id].pos))
	check(ui.selected==id,"select "+id)
	await tile(at)
	check(ui.dest==Pack.coord(at),"choose "+at)
	if target=="":
		await click("wait")
	else:
		if target=="event":
			await click("event")
		else:
			await tile(target)
		await click("confirm")
	for frame in 90:
		if ui.motion==null:
			break
		ui._process(0.05)
	await process_frame
	await process_frame
	check(ui.motion==null,"animation completed "+id)
	check(ui.selected=="" and ui.b.units[id].used,"commit "+id)

func finish():
	await click("end")
	if ui.modal=="end":
		await click("finish")
	for i in 50:
		if ui.b.phase=="ally":
			break
		ui._process(1)
	await process_frame
	await process_frame
	check(ui.b.phase=="ally","next phase")

func run():
	ui = load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.archive.save_prefix = "test_"
	await process_frame
	await process_frame
	check(ui.modal=="home","home")
	await click("resume")
	await click("back")
	await click("new")
	check(ui.modal=="intro","intro")
	await click("menu")
	await click("help")
	await click("back")
	await click("back")
	check(ui.modal=="intro","back to intro")
	await click("back")
	await click("threat")
	check(not ui.threat.is_empty(),"threat")
	await click("threat")
	await tile("C4")
	await tile("E4")
	await tile("F5")
	await press(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	check(ui.b.history.is_empty() and ui.action=="","cancel attack")
	await click("back")
	await click("back")
	await order("archer","E4","F5")
	await order("leader","E5","F5")
	await order("grain","C5")
	await order("rider","G2")
	await finish()
	await order("archer","E4","F5")
	await order("leader","E5","F5")
	await order("grain","D5")
	await order("rider","H2","event")
	await click("menu")
	await click("save")
	await finish()
	await click("menu")
	await click("manual")
	check(ui.b.turn==2 and ui.b.pending.size()==1,"manual")
	await finish()
	await click("menu")
	await click("auto")
	check(ui.b.turn==3 and "raider" in ui.b.units,"auto")
	await order("leader","H5","I5")
	await order("grain","G5")
	await order("healer","E5")
	await order("rider","I4","I5")
	await finish()
	await order("leader","H6")
	await order("grain","J5")
	await order("healer","E5","E5")
	await finish()
	await order("grain","L5")
	check(ui.b.outcome=="win" and ui.modal=="outro","victory")
	await click("next")
	await click("next")
	check(ui.modal=="result","results")
	await click("menu")
	await click("packs")
	await click("level0")
	check(ui.modal=="intro" and ui.b.turn==1,"restart via packs")
	var custom = ui.pack.data.duplicate(true)
	custom.actors.rider.name = "유하"
	custom.battles[0].allies.rider = "B2"
	custom.battles[0].intro = [["rider","강 건너에 군량을 기다리는 사람이 있다. ".repeat(8)]]
	var copy = Pack.new()
	check(copy.validate(custom) == "","custom pack validated")
	ui.start(copy)
	check(ui.b.name_of("rider") == "유하" and ui.b.occupant(Pack.coord("B2"))=="rider","custom actor")
	check(ui.dialogue.size()>1,"long dialogue paginated")
	ui.sound.silence()
	await create_timer(0.25).timeout
	print("UI: ",count," checks, ",failed," failures")
	quit(1 if failed else 0)
