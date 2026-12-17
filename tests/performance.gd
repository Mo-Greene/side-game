extends SceneTree
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")

func measure(label,repetitions,fn):
	var results=[]
	for sample in 7:
		var start=Time.get_ticks_usec()
		for i in repetitions:
			fn.call()
		results.append(float(Time.get_ticks_usec()-start)/repetitions)
	results.sort()
	print(label," median_us=",snappedf(results[3],0.1)," samples=",7*repetitions)

func signature(b,id):
	var result=b.paths(id,999999)
	var lines=[]
	for v in result.costs:
		lines.append("%s:%d:%s"%[Pack.label(v),result.costs[v],str(result.prev.get(v))])
	lines.sort()
	return "|".join(lines).sha256_text()

func _initialize():
	var pack=Pack.new()
	if pack.read("res://packs/river/legacy03.json","granary")!="":
		quit(1)
		return
	var b=Battle.new(pack)
	var small=signature(b,"scout")
	print("12x9 route signature ",small)
	measure("ally movement",200,func():b.paths("rider"))
	measure("raid planning",35,func():b.plan("scout"))
	b.units.scout.ai="chase"
	measure("pursuit planning",35,func():b.plan("scout"))
	var enlarged=pack.battle.map
	enlarged.clear()
	for i in 50:
		enlarged.append(".".repeat(26) if i%7 else "....TT..T..TT..T..TT......")
	pack.size=Vector2i(26,50)
	pack.field=Pack.Field.new()
	pack.field.load_map(pack.battle,pack.data.terrain)
	b.units.scout.pos=Vector2i(24,47)
	var large=signature(b,"scout")
	print("26x50 route signature ",large)
	measure("26x50 pursuit",2,func():b.plan("scout"))
	if small!="f6862acc07c22e5340110e4c9af2f64396d3a75988907675b6bccb8024d8c317" or large!="0f49147f98aa88bbd46de95f18dae1387ded60c89d5f42f76bdbe79c97db11ef":
		printerr("Movement costs or path tie-break changed")
		quit(1)
		return
	var terrain=Pack.new()
	if terrain.read("res://packs/river/pack.json","granary")!="":
		quit(1)
		return
	var hills=Battle.new(terrain)
	measure("12x10 slopes ally movement",200,func():hills.paths("rider"))
	measure("12x10 slopes raid planning",35,func():hills.plan("scout"))
	hills.units.scout.ai="chase"
	measure("12x10 slopes pursuit planning",35,func():hills.plan("scout"))
	quit()
