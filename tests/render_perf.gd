extends SceneTree

# Run against either Windows package at the same window size. Time between
# requesting a refreshed board and pre-draw, not GPU time or in-game FPS.
var ui
var entries = []

func _initialize():
	call_deferred("run")

func run():
	ui = load("res://game/main.tscn").instantiate()
	root.add_child(ui)
	ui.set_process_input(false)
	ui.sound.enabled=false
	ui.archive.save_prefix="render_perf_"
	ui.click("new")
	ui.cancel()
	ui.select("archer")
	await profile("Board refresh CPU")
	if "--overlay" in OS.get_cmdline_user_args():
		ui.click("heights")
		await profile("Height overlay CPU")
		var data=ui.pack.data.duplicate(true)
		var map=data.battles[0]
		for y in 50:
			if y<map.map.size():
				map.map[y]=map.map[y].rpad(26,"g")
				map.heights[y]=map.heights[y].rpad(26,"0")
			else:
				map.map.append("gg.T..ggggg...TT.ggg.g.g..")
				map.heights.append("00111111000000111100000111")
		var p=ui.Pack.new()
		var error=p.validate(data)
		if error!="":
			printerr(error)
			quit(1)
			return
		ui.start(p)
		ui.cancel()
		ui.select("archer")
		ui.show_heights=true
		await profile("26x50 overlay CPU")
		ui.zoom_at(5,ui.point(Vector2i(3,3)))
		await profile("26x50 zoomed overlay CPU")
	quit()

func profile(label):
	entries.clear()
	for i in 145:
		await process_frame
		ui.hover = Vector2i(2+i%3,3)
		var start = Time.get_ticks_usec()
		ui.queue_redraw()
		await RenderingServer.frame_pre_draw
		var t = Time.get_ticks_usec()-start
		if i>=25:
			entries.append(t)
	entries.sort()
	print(label,": window=",root.size," samples=",entries.size()," median_us=",entries[60]," p95_us=",entries[113]," ground_draws=",ui.get("ground_draws")," idle_mode=",OS.low_processor_usage_mode)
