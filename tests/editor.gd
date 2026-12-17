extends SceneTree
const Pack = preload("res://game/pack.gd")
var errors=0
var checks=0
func check(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func _initialize():
	call_deferred("run")

func run():
	var ui=load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.sound.enabled=false
	ui.archive.save_prefix="editor_test_"
	ui.archive.root=ProjectSettings.globalize_path("user://drafts")
	await process_frame
	ui.open_menu()
	ui.click("editor")
	var e=ui.editor
	await process_frame
	check(e.validate_draft(),"source valid")
	check(e.preview.texture!=null,"sprite fallback")
	var original_map=e.stage.map.duplicate()
	var original_heights=e.stage.heights.duplicate()
	e.map_width.value=11
	e.resize_map()
	check(e.stage.map==original_map and e.undo.is_empty() and "L5" in e.hint.text,"cannot crop an escort goal")
	e.map_width.value=14
	e.map_rows.value=11
	e.resize_map()
	check(e.stage.map.size()==11 and e.stage.map[0]==original_map[0]+"__" and e.stage.map[10]=="_".repeat(14),"new space starts outside field")
	check(e.stage.heights[0]==original_heights[0]+"00" and e.stage.heights[10]=="0".repeat(14) and e.validate_draft(),"height layer resizes with map")
	e.toggle_preview()
	check(e.field_preview.p.field.size==Vector2i(14,11) and e.field_preview.p.field.active_count==78,"resized preview mask")
	e.undo_map()
	check(e.stage.map==original_map and e.stage.heights==original_heights and e.map_width.value==12 and e.map_rows.value==9 and not e.field_preview.visible,"undo dimensions and preview together")
	e.map_rows.value=8
	e.resize_map()
	check(e.stage.map.size()==8 and e.stage.heights.size()==8 and e.validate_draft(),"safe crop")
	e.undo_map()
	e.switch_stage(1)
	e.map_rows.value=7
	e.resize_map()
	check(e.stage.map.size()==10 and e.undo.is_empty(),"protect storehouse and reinforcements")
	e.switch_stage(0)
	var at=Vector2i(1,1)
	e.terrain_select.select(e.data.terrain.keys().find("T"))
	e.edit_tile(at)
	check(e.stage.map[at.y][at.x]=="T","paint")
	e.undo_map()
	check(e.stage.map[at.y]==ui.pack.battle.map[at.y],"undo")
	e.mode.select(3)
	e.tool_changed(3)
	e.height_select.select(2)
	var old_levels=e.stage.heights.duplicate()
	var press=InputEventMouseButton.new()
	press.position=e.origin+Vector2(1.5,3.5)*e.cell
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	e._gui_input(press)
	var drag=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=e.origin+Vector2(4.5,3.5)*e.cell
	e._gui_input(drag)
	check(e.stage.heights[3].substr(1,4)=="2222","height drag interpolates skipped cells")
	e.undo_map()
	check(e.stage.heights==old_levels,"brush stroke undo")
	e.edit_tile(Vector2i(1,3))
	e.mode.select(0)
	e.tool_changed(0)
	e.terrain_select.select(e.data.terrain.keys().find("_"))
	e.edit_tile(Vector2i(1,3))
	check(e.stage.map[3][1]=="_" and e.stage.heights[3][1]=="0","void clears height")
	e.undo_map()
	check(e.stage.heights[3][1]=="2","void undo restores height")
	e.toggle_preview()
	await process_frame
	check(e.field_preview.visible and e.field_preview.p.field.height(Vector2i(1,3))==2,"shared relief renderer")
	e.edit_tile(Vector2i(1,3))
	check(e.stage.map[3][1]!="_","preview is read-only")
	e.toggle_preview()
	e.add_officer()
	e.actor_name.text_changed.emit("유하")
	e.edit_tile(at)
	check(e.stage.allies.guest1=="B2","place")
	e.words.text_changed.emit()
	e.words.text="우리가 강을 지키겠습니다."
	e.words.text_changed.emit()
	e.speaker.item_selected.emit(e.data.actors.keys().find("guest1"))
	var test_image=Image.create(96,64,false,Image.FORMAT_RGBA8)
	test_image.fill(Color("efcb89"))
	test_image.save_png("user://test.png")
	e.import_portrait("user://test.png")
	check(e.preview.texture.get_width()==96,"portrait import")
	e.mode.select(0)
	e.terrain_select.select(e.data.terrain.keys().find("~"))
	e.edit_tile(at)
	check(not e.validate_draft(),"invalid placement")
	e.undo_map()
	var output=ui.archive.root.path_join(e.draft_id).path_join("pack.json")
	check(e.validate_draft(),"valid placement")
	e.save_copy()
	var p=Pack.new()
	check(p.read(output)=="","saved file")
	check(p.battle.intro[0]==["guest1","우리가 강을 지키겠습니다."],"dialogue")
	check(p.battle.allies.guest1=="B2" and p.data.actors.guest1.name=="유하","saved officer")
	check(p.field.height(Vector2i(1,3))==2 and not p.inside(Vector2i.ZERO),"terrain and void round trip")
	check(not ui.Battle.new(p).paths("archer").costs.has(Vector2i(1,3)),"saved cliff blocks movement")
	check(p.portrait("guest1").get_width()==96 and p.portrait("leader")==null,"custom portrait")
	check(not ui.pack.data.actors.has("guest1"),"source not touched")
	ui.start(p)
	await process_frame
	check("guest1" in ui.b.units and ui.dialogue[0][0]=="guest1","launch saved scenario")
	print("Editor: ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
