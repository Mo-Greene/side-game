extends SceneTree

const Pack = preload("res://game/pack.gd")
var game
var checked=0
var failed=0

func check(ok,label):
	checked+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)

func mouse(key,pos,pressed=true):
	var event=InputEventMouseButton.new()
	event.pressed=pressed
	event.position=pos
	event.button_index=key
	game._input(event)

func keypress(code):
	var event=InputEventKey.new()
	event.pressed=true
	event.keycode=code
	game._input(event)

func visible_pick(tile):
	var center=game.point(tile)
	var ground_center=game.ground.transform*(game.ground.origin+(game.pack.field.top(tile)+Vector2.ONE*0.5)*game.ground.cell)
	return center.is_equal_approx(ground_center) and game.tile_at(center)==tile

func _initialize():
	call_deferred("run")

func run():
	game=load("res://game/main.tscn").instantiate()
	root.add_child(game)
	game.sound.enabled=false
	game.archive.save_prefix="camera_test_"
	game.set_process(false)
	game.click("new")
	game.cancel()
	await process_frame
	await process_frame
	var redraws=game.ground_draws
	keypress(KEY_G)
	await process_frame
	await process_frame
	var levels=game.levels_draws
	check(levels>0 and game.levels_layer.visible,"height guide drawn")
	for i in 3:
		game.hover=Vector2i(2+i,3)
		game.queue_redraw()
		await process_frame
	check(levels==game.levels_draws,"hover reuses height guide")
	var anchor=Pack.coord("E3")
	var pixel=game.point(anchor)
	var initial=game.cell
	mouse(MOUSE_BUTTON_WHEEL_UP,pixel)
	await process_frame
	await process_frame
	check(levels<game.levels_draws and game.levels_layer.position.is_equal_approx(game.origin),"zoom updates height guide")
	check(game.cell>initial and game.point(anchor).is_equal_approx(pixel),"zoom anchors a raised tile")
	check(visible_pick(anchor),"ground and unit projections agree")
	mouse(MOUSE_BUTTON_WHEEL_UP,Vector2(1320,340))
	check(is_equal_approx(game.cell,initial*1.32),"wheel over sidebar is ignored")
	mouse(MOUSE_BUTTON_MIDDLE,pixel)
	var move=InputEventMouseMotion.new()
	move.position=pixel+Vector2(54,38)
	move.relative=Vector2(54,38)
	move.button_mask=MOUSE_BUTTON_MASK_MIDDLE
	game._input(move)
	check(game.point(anchor).is_equal_approx(move.position) and visible_pick(anchor),"drag adjusts rendering and picking together")
	mouse(MOUSE_BUTTON_MIDDLE,move.position,false)
	check(not game.panning and game.b.history.is_empty(),"panning does not issue orders")
	keypress(KEY_RIGHT)
	check(visible_pick(anchor) and game.point(anchor).x<move.position.x,"keyboard navigation")
	for i in 8:
		mouse(MOUSE_BUTTON_WHEEL_UP,game.MAP_CENTER)
	check(game.cell==game.MAX_CELL,"upper limit")
	game.place_view(Vector2(-10000,-10000))
	check(visible_pick(Pack.coord("L5")),"right edge reachable")
	check(game.tile_at(Vector2(1060,450))==Pack.INVALID and game.tile_at(Vector2(610,72))==Pack.INVALID,"HUD masks the board")
	game.place_view(Vector2(10000,10000))
	check(visible_pick(Pack.coord("C1")),"mountains at upper edge reachable")
	game.frame_tiles([Pack.coord("C4"),anchor,Pack.coord("F5")])
	for label in ["C4","E3"]:
		mouse(MOUSE_BUTTON_LEFT,game.point(Pack.coord(label)))
	var aim=InputEventMouseMotion.new()
	aim.position=game.point(Pack.coord("B3"))
	game._input(aim)
	check(game.hover==Pack.coord("B3") and "C3 숲" in game.barrier_text(game.hover) and game.action=="" and game.dest==anchor and game.b.history.is_empty(),"hover explains the forest without issuing an order")
	mouse(MOUSE_BUTTON_LEFT,game.point(Pack.coord("F5")))
	check(game.dest==anchor and game.target=="guard" and game.selected=="archer","high shot selected while zoomed")
	game.place_view(Vector2(-10000,-10000))
	game.click("confirm")
	await process_frame
	await process_frame
	check(not game.levels_layer.visible,"animation suppresses guide")
	check(game.motion!=null and visible_pick(anchor) and visible_pick(Pack.coord("F5")),"camera includes impact")
	check(game.b.units.guard.hp==23,"camera does not affect damage")
	game.click("skip")
	await process_frame
	await process_frame
	check(game.levels_layer.visible,"guide restored")
	check(game.ground_draws==redraws,"no terrain rebuild during zoom, pan or combat")
	keypress(KEY_HOME)
	check(game.cell==initial and game.origin==game.fit_origin and game.ground.transform.is_equal_approx(Transform2D.IDENTITY),"home resets projection")
	mouse(MOUSE_BUTTON_WHEEL_DOWN,pixel)
	check(game.cell==initial,"lower limit")
	game.open_menu()
	mouse(MOUSE_BUTTON_WHEEL_UP,pixel)
	check(game.cell==initial,"camera locked under menus")
	game.cancel()
	var draft=game.pack.data.duplicate(true)
	var field=draft.battles[0]
	for i in 50:
		if i<field.map.size():
			field.map[i]=field.map[i].rpad(26,"g")
			field.heights[i]=field.heights[i].rpad(26,"0")
		else:
			field.map.append("g".repeat(26))
			field.heights.append("0".repeat(26))
	field.heights[49][25]="4"
	var large=Pack.new()
	check(large.validate(draft)=="","maximum-size map")
	game.start(large)
	game.cancel()
	game.zoom_at(20,game.MAP_CENTER)
	game.place_view(Vector2(-50000,-50000))
	check(visible_pick(Pack.coord("Z50")),"last raised cell on 26 x 50 board")
	keypress(KEY_TAB)
	check(game.selected!="" and visible_pick(game.b.units[game.selected].pos),"tab brings an offscreen ally into view")
	game.frame_tiles([Pack.coord("Z50"),Pack.coord("C1")])
	check(visible_pick(Pack.coord("Z50")) and visible_pick(Pack.coord("C1")),"action spanning the whole board")
	print("Camera: ",checked," checks, ",failed," failures")
	quit(1 if failed else 0)
