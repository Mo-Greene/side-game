extends SceneTree

# Deterministic GPU captures. Run in a graphical session with --script tests/motions.gd.
const Pack = preload("res://game/pack.gd")
const CELL = Vector2i(330,222)
var ui
var sheet
var frames = 0

func _initialize():
	call_deferred("run")

func shot():
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func order(id,loc,victim):
	ui.select(id)
	ui.board_click(Pack.coord(loc))
	ui.board_click(ui.b.units[victim].pos)
	ui.click("confirm")
	if ui.motion==null:
		printerr("No motion for ",id," ",loc," ",victim)
		quit(1)

func strip(row,center,times):
	var area = Rect2i(Vector2i(ui.point(Pack.coord(center)))-CELL/2+Vector2i(26,-48 if row==3 else -16),CELL)
	for i in times.size():
		ui._process(times[i]-ui.motion.elapsed)
		var img = await shot()
		sheet.blit_rect(img,area,Vector2i(i*(CELL.x+3),row*(CELL.y+3)))
		if row==0 and i==3 or row==1 and i==2:
			img.save_png("res://dist/"+("counter" if row==0 else "arrow")+".png")
	ui.click("skip")

func capture(seconds):
	var n = ceili(seconds*24.0)
	for i in n:
		var img = await shot()
		var clip = img.get_region(Rect2i(144,217,624,390))
		clip.save_png("res://.tools/motion-frames/f%04d.png"%frames)
		frames+=1
		ui._process(1.0/24.0)

func run():
	root.size = Vector2i(1440,900)
	ui = load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.set_process(false)
	ui.set_process_input(false)
	ui.sound.enabled = false
	ui.archive.save_prefix = "capture_"
	ui.click("new")
	ui.cancel()
	await shot()
	sheet = Image.create(CELL.x*4+9,CELL.y*4+9,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("10292a"))
	var original = ui.pack
	order("leader","E5","guard")
	var ex = ui.motion.exchanges.front()
	await strip(0,"E5",[ui.motion.walk*0.52,ex.release-0.015,ex.impact+0.054,ui.motion.exchanges[1].impact+0.055])
	ui.start(original)
	ui.cancel()
	order("archer","D4","guard")
	ex = ui.motion.exchanges.front()
	await strip(1,"E5",[ex.release-0.06,ex.release+0.04,lerpf(ex.release,ex.impact,0.55),ex.impact+0.085])
	ui.start(original)
	ui.cancel()
	ui.b.units.rider.pos=Pack.coord("D4")
	order("rider","E5","guard")
	ex = ui.motion.exchanges.front()
	await strip(2,"E5",[ui.motion.walk*0.65,ex.release-0.02,ex.impact-0.025,ex.impact+0.11])
	ui.b.units.leader.hp-=6
	order("healer","D6","leader")
	ex = ui.motion.exchanges.front()
	await strip(3,"D6",[ex.release-0.1,ex.release+0.055,ex.impact+0.08,ex.impact+0.25])
	print("Motion sheet ",sheet.get_size()," result=",sheet.save_png("res://dist/motions.png"))
	if "--frames" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tools/motion-frames"))
		ui.start(original)
		ui.cancel()
		await capture(0.25)
		order("archer","E3","guard")
		await capture(ui.motion.duration+0.19)
		order("leader","E5","guard")
		await capture(ui.motion.duration+0.23)
		order("healer","D6","leader")
		await capture(ui.motion.duration+0.24)
		ui.click("end")
		ui.click("finish")
		await capture(2.45)
		print("Recorded frames ",frames)
	quit()
