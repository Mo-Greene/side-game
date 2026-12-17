extends SceneTree

const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
var base = Pack.new()
var checks = 0
var failed = 0

func check(condition,desc):
	checks+=1
	if not condition:
		failed+=1
		printerr("FAIL ",desc)

func at(label):
	return Pack.coord(label)

# Start with a plain test field so that each case varies one rule at a time.
func fixture(elevations={},features={}):
	var data = base.data.duplicate(true)
	data.battles.resize(1)
	var level = data.battles[0]
	level.erase("next")
	for i in level.map.size():
		level.map[i] = ".".repeat(12)
		level.heights[i] = "0".repeat(12)
	for key in elevations:
		var v = at(key)
		level.heights[v.y][v.x] = str(elevations[key])
	for key in features:
		var v = at(key)
		level.map[v.y][v.x] = features[key]
	return data

func battle(elevations={},features={}):
	var pack = Pack.new()
	var err = pack.validate(fixture(elevations,features))
	check(err=="",err)
	return Battle.new(pack)

func test_shape():
	var sizes = []
	for stage in base.data.battles:
		var p = base.instance(stage.id,{"flags":{},"order":[],"jobs":{},"gear":{}})
		var f = p.field
		sizes.append(f.active_count)
		var picks = true
		var edges = true
		var symmetrical = true
		var cells = []
		for y in p.size.y:
			for x in p.size.x:
				var v = Vector2i(x,y)
				if not f.contains(v):
					edges = edges and f.pick(Vector2(v)+Vector2(0.5,0.5))==Pack.INVALID and p.cost("leader",v)==0
					continue
				cells.append(v)
				picks = picks and f.pick(f.top(v)+Vector2(0.5,0.5))==v
				if v in f.outlines:
					var poly = f.outlines[v].points
					edges = edges and Geometry2D.triangulate_polygon(poly).size()>0
		for a in cells:
			for b in cells:
				if f.clear_line(a,b)!=f.clear_line(b,a):
					symmetrical = false
					break
		check(picks,stage.id+" every raised cell picks itself")
		check(edges,stage.id+" every border triangulates and void is unpickable")
		check(symmetrical,stage.id+" line of sight symmetric for every cell pair")
		var b = Battle.new(p)
		var valid = true
		for id in b.units:
			var area = b.paths(id)
			for cell in area.costs:
				var path = Battle.route(area.prev,cell)
				var cost = 0
				for i in range(1,path.size()):
					var price = f.movement(path[i-1],path[i],p.cost(id,path[i]))
					valid = valid and price>0 and Battle.distance(path[i-1],path[i])==1
					cost+=price
				valid = valid and cost==area.costs[cell] and cost<=p.stats(id).move
		check(valid,stage.id+" all displayed paths obey terrain and budget")
	check(sizes==[78,85,94],"different contours on all maps")
	check(base.field.pick(base.field.top(at("A4"))+Vector2(0.01,0.01))==Pack.INVALID,"cut-off corner not selectable")
	var again = Pack.Field.new()
	check(again.load_map(base.battle,base.data.terrain)=="","compile raised terrain")
	check(again.load_map({"map":["..",".."]},base.data.terrain)=="" and again.active_count==4 and again.max_height==0 and not again.check_sight and again.contains(Vector2i.ZERO) and again.outlines.is_empty(),"replacing terrain clears previous heights, edges and holes")

func test_movement():
	var b=battle({"E5":1})
	check(b.paths("leader").costs.get(at("E5"))==2,"one uphill step")
	check(b.p.field.movement(at("E5"),at("D5"),1)==1,"downhill")
	b=battle({"E5":1},{"E5":"s"})
	check(b.paths("leader").costs[at("E5")]==1,"ramp")
	b=battle({"E5":2})
	check(not at("E5") in b.paths("leader",9999).costs,"isolated cliff not reachable by detour")
	check(not b.act("leader",at("E5"),"wait"),"cannot bypass movement using a command")
	check(not b.reaches("leader",at("E5"),at("F5")) and not b.reaches("guard",at("F5"),at("E5")),"melee cannot cross a cliff")
	b=battle({},{"C5":"m","D2":"T","E5":"#","D4":"_","D6":"^"})
	check(b.p.cost("rider",at("D2"))==3 and b.p.cost("archer",at("D2"))==2,"forest price by class")
	check(b.p.cost("grain",at("C5"))==0 and b.p.cost("leader",at("C5"))==2,"marsh blocks cart")
	var moves=b.paths("leader",9999).costs
	check(not at("E5") in moves and not at("D4") in moves and not at("D6") in moves,"wall void peak block all routes")
	check(not b.p.inside(at("D4")) and b.p.inside(at("E5")),"void and wall are distinct")
	b=battle({},{"E5":"G"})
	check(at("E5") in b.paths("leader").costs and b.p.terrain(at("E5")).def==2,"gate offers cover")
	b=battle({},{"E5":"g"})
	check(b.forecast("rider",at("E5"),"guard")==[11,6] and b.forecast("leader",at("E5"),"guard")==[7,3],"meadow favors cavalry only")
	check(b.act("rider",at("E5"),"attack","guard") and b.units.guard.hp==23,"meadow bonus uses arrival tile")
	b=battle({},{"F5":"g"})
	b.units.guard.pos=at("A1")
	b.units.hunter.pos=at("F5")
	b.p.data.actors.hunter["class"]="horse"
	check(b.forecast("leader",at("E5"),"hunter")==[12,5],"counter uses terrain of responding unit")

func test_live_field():
	var b=Battle.new(base)
	var moves=b.paths("archer")
	check(moves.costs[at("D4")]==1 and moves.costs[at("E3")]==3,"two actual approach routes")
	check(b.targets("archer",at("E3")).has("guard"),"reachable shot from high trail")
	check(b.forecast("archer",at("D4"),"guard")==[9,0],"low road forecast")
	check(b.forecast("archer",at("E3"),"guard")==[11,0],"ridge forecast")
	var cover=b.attack_area("archer",at("E3"))
	check(cover.obstacles.get(at("B3"))==at("C3") and cover.blocked.get(at("B3"))=="시야 차단","hover explains first visible forest obstruction")
	check(not at("F5") in cover.obstacles,"no obstruction to guard")
	check(b.act("archer",at("E3"),"attack","guard") and b.units.guard.hp==23,"live high shot applies")
	for level in base.data.battles:
		var pack=base.instance(level.id,{"flags":{},"order":[],"jobs":{},"gear":{}})
		var scene=Battle.new(pack)
		var synced=true
		for id in scene.units:
			var u=scene.units[id]
			if u.ai!="":
				continue
			for stop in scene.paths(id).costs:
				var targets=scene.targets(id,stop)
				var area=scene.attack_area(id,stop)
				for other in scene.units:
					var unit=scene.units[other]
					if unit.ai!="":
						synced=synced and ((unit.pos in area.open)==(targets.get(other)=="attack"))
						synced=synced and (not unit.pos in area.blocked or not other in targets)
		check(synced,level.id+" all attack overlays agree with legal targets")

func test_sight():
	var b=battle()
	check(not b.reaches("archer",at("C4"),at("F5")),"four tiles too far on level ground")
	b=battle({"C4":1})
	var archer = b.units.archer.pos
	check(b.reaches("archer",archer,at("F5")),"high bow gains one range")
	check(b.forecast("archer",archer,"guard")==[11,0],"height and class damage stack")
	check(b.approaches("archer",b.paths("archer")).guard.dest==archer,"high-ground shortcut")
	check(b.act("archer",archer,"attack","guard") and b.units.guard.hp==23,"actual high shot")
	b=battle({"E5":1})
	var f=b.forecast("leader",at("E5"),"guard")
	check(f==[9,2],"forecast uses arrival height and uphill counter")
	check(b.act("leader",at("E5"),"attack","guard") and b.units.guard.hp==25 and b.units.leader.hp==32,"counter matches terrain forecast")
	b=battle({"F5":1})
	check(b.forecast("leader",at("E5"),"guard")==[5,4],"uphill and downhill swap")
	for symbol in ["#","^","_","T"]:
		b=battle({},{"E4":symbol})
		b.units.guard.pos=at("F4")
		check(not b.reaches("archer",at("C4"),at("F4")),"screen "+symbol)
		check(b.p.field.first_blocker(at("C4"),at("F4"))==at("E4"),"obstacle coordinate "+symbol)
		check(not b.act("archer",at("C4"),"attack","guard"),"screen enforced by rules "+symbol)
		b.p.level=2
		check("guard" not in b.skill_targets("archer",at("C4")),"skill obeys cover "+symbol)
	b=battle({"C4":1},{"D4":"T"})
	check(b.reaches("archer",at("C4"),at("F4")),"elevated view over low trees")
	b=battle({"D4":2})
	check(not b.reaches("archer",at("C4"),at("F4")),"ridge occludes target")
	b=battle({},{"D4":"G","E4":"~"})
	check(b.reaches("archer",at("C4"),at("F4")),"gate and water leave a clear shot")
	b=battle({},{"D4":"#","C5":"#"})
	check(not b.p.field.clear_line(at("C4"),at("D5")),"sealed corner")
	b=battle({},{"D4":"#"})
	check(b.p.field.clear_line(at("C4"),at("D5")),"one open corner")
	b=battle({},{"C5":"#"})
	b.units.archer.hp-=5
	check("archer" not in b.targets("healer",at("C6")),"healing respects walls")

func test_ai():
	var b=battle({},{"H5":"#"})
	b.units.guard.pos=at("F2")
	b.units.leader.pos=at("F5")
	var threat=b.threat_for("hunter")
	check(at("F5") not in threat and b.plan("hunter")[1]=="","wall blocks enemy planning and warning")
	b=battle({"I5":1})
	b.units.guard.pos=at("F2")
	b.units.leader.pos=at("E5")
	check(at("E5") in b.threat_for("hunter") and b.plan("hunter")[1]=="leader","enemy uses high ground")
	b=battle({"G5":2,"H5":2,"I5":2})
	b.units.guard.ai="chase"
	b.units.guard.pos=at("I5")
	var order=b.plan("guard")
	check(order[1]=="" and order[2]==[at("I5")],"chaser stranded on mesa")
	b=battle({"I5":2,"H5":1},{"H5":"s"})
	b.units.hunter.pos=at("I3")
	b.units.guard.pos=at("I5")
	b.units.guard.ai="chase"
	order=b.plan("guard")
	check(order[2][1]==at("H5"),"AI takes the pass")
	var custom=fixture({"E5":1},{"E5":"T"})
	custom.terrain["T"].costByClass.spear=3
	var p=Pack.new()
	check(p.validate(custom)=="","custom terrain with expensive uphill move")
	b=Battle.new(p)
	var all_routes=b.paths("guard",99999999)
	check(at("E5") not in all_routes.costs,"multi-turn routes cannot pool movement across turns to enter a steep forest")
	check(at("D4") in all_routes.costs,"detour remains available")

func test_invalid():
	for bad in [fixture({"L5":4}),fixture({},{"D5":"_"}),fixture({"D4":1},{"D4":"_"}),fixture({},{"L5":"_"})]:
		check(Pack.new().validate(bad)!="","invalid terrain or unreachable objective")
	var d=fixture()
	d.battles[0].heights[2]="0"
	check(Pack.new().validate(d)!="","invalid height width")
	d=fixture()
	d.battles[0].heights[1]="001020504030"
	check(Pack.new().validate(d)!="","out-of-range elevation")
	d=fixture()
	d.battles[0].heights.pop_back()
	check(Pack.new().validate(d)!="","invalid height count")
	d=fixture()
	d.terrain["#"].screen=-1
	check(Pack.new().validate(d)!="","negative occlusion")
	d=fixture()
	d.terrain["T"].costByClass.horse=0
	check(Pack.new().validate(d)!="","zero-cost terrain rejected")
	d=fixture()
	d.terrain["g"].atkByClass={"unknown":3}
	check(Pack.new().validate(d)!="","unknown class in terrain bonus rejected")
	check(Pack.new().validate(fixture({},{"H2":"#"}))!="","beacon cannot be placed on top of a wall")
	check(Pack.new().validate(fixture({"H2":4}))!="","reject a beacon on an inaccessible cliff")

func _initialize():
	check(base.read("res://packs/river/pack.json")=="","base")
	test_shape()
	test_movement()
	test_live_field()
	test_sight()
	test_ai()
	test_invalid()
	print("Terrain: ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
