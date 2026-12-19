extends SceneTree

# UI integration test for jojo_pilot: ZoC stop visualization, debate modal,
# cut-in playback/skip, and v2 camp 3-slot gear & codex tab.
const Pack = preload("res://game/pack.gd")
var ui
var checks = 0
var failed = 0

func check(ok: bool, msg: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL [PilotUI] ", msg)

func _initialize():
	call_deferred("run")

func press(pos: Vector2, btn = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.position = pos
	e.button_index = btn
	e.pressed = true
	ui._input(e)
	await process_frame
	await process_frame

func click_btn(key: String):
	for hit in ui.buttons:
		if hit[1] == key:
			await press(hit[0].get_center())
			return true
	check(false, "missing button " + key + " in modal=" + ui.modal)
	return false

func run():
	ui = load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.archive.save_prefix = "pilot_ui_"
	ui.sound.enabled = false
	await process_frame
	await process_frame

	var pilot = Pack.new()
	check(pilot.read("res://packs/jojo_pilot/pack.json") == "", "load jojo_pilot")
	ui.start(pilot, true) # Start in v2 camp
	await process_frame
	await process_frame
	check(ui.modal == "camp", "opened v2 camp")
	await click_btn("v2gear:red_hare")
	check(ui.pack.campaign.find_owner("red_hare") == ui.camp_view.camp_id, "equipped red_hare in v2 camp")
	await click_btn("shop")
	await click_btn("v2buy:bean")
	check(ui.pack.campaign.gold == 420, "bought bean in camp shop")
	await click_btn("codex")
	check(ui.camp_view.show_codex, "opened treasure codex")
	await click_btn("codex")
	await click_btn("deploy")
	await process_frame
	await process_frame
	check(ui.modal == "intro", "deployed into intro dialogue")
	await click_btn("back")
	check(ui.modal == "", "entered battle board")

	# Verify ZoC: caocao equipped red_hare (ignore_zoc), whereas xun is stopped at E5 ZoC
	await press(ui.point(Pack.coord("D5")))
	check(ui.selected == "caocao" and ui.reach.get("zoc_stops", {}).is_empty(), "red_hare grants ignore_zoc to caocao")
	await press(ui.point(Pack.coord("C4")))
	check(ui.selected == "xun" and Pack.coord("E5") in ui.reach.get("zoc_stops", {}), "xun stopped by enemy ZoC at E5")

	# Move caocao adjacent to chen_gong (I5) via setup and trigger debate modal
	ui.clear_selection()
	ui.b.units.caocao.pos = Pack.coord("G5")
	await press(ui.point(Pack.coord("G5")))
	await press(ui.point(Pack.coord("H5")))
	await click_btn("wait")
	for _i in 40:
		if ui.motion == null:
			break
		ui._process(0.05)
	await process_frame
	await process_frame
	check(ui.modal == "interaction", "debate modal opened after adjacent move")
	await click_btn("interact:1")
	await process_frame
	check(ui.cutin_view.active(), "cut-in activated after debate choice")
	var sp = InputEventKey.new()
	sp.keycode = KEY_SPACE
	sp.pressed = true
	ui._input(sp)
	await process_frame
	check(not ui.cutin_view.active(), "Space skipped cut-in cleanly")
	check(ui.pack.campaign.alignment == 25, "alignment updated in UI flow")

	ui.sound.silence()
	print("PilotUI: ", checks, " checks, ", failed, " failures")
	quit(1 if failed else 0)
