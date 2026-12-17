extends SceneTree
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
const Archive = preload("res://game/archive.gd")
var archive = Archive.new()
var base = Pack.new()
var checks = 0
var failures = 0
var crossing_history = []

func check(test,msg):
	checks+=1
	if not test:
		failures+=1
		printerr("FAIL ",msg)

func end(b):
	b.end_turn()
	while b.outcome=="" and b.phase=="enemy":
		b.enemy_step()

func order(b,id,dest,what="wait",target=""):
	check(b.act(id,Pack.coord(dest),what,target),[b.p.battle.id,b.turn,id,dest,what,target])

func crossing(lit):
	var b = Battle.new(base)
	order(b,"archer","E4","attack","guard")
	order(b,"leader","E5","attack","guard")
	order(b,"grain","C5")
	order(b,"rider","G2")
	end(b)
	order(b,"archer","E4","attack","guard")
	order(b,"leader","E5","attack","guard")
	order(b,"grain","D5")
	order(b,"rider","H2","event" if lit else "wait")
	end(b)
	order(b,"leader","H5","attack","hunter")
	order(b,"grain","G5")
	order(b,"healer","E5")
	order(b,"rider","I4","attack","hunter")
	end(b)
	order(b,"leader","H6")
	order(b,"grain","J5")
	if lit:
		order(b,"healer","E5","heal","healer")
	end(b)
	order(b,"grain","L5")
	crossing_history = b.history.duplicate(true)
	return b.next_pack()

# Deterministic playtester. It can only issue the same legal orders as a player.
func play(b,id,escape):
	var best = []
	var high = -INF
	var area = b.paths(id)
	var stage = b.p.battle.id
	var priorities = {"leader":"E2","rider":"E8","archer":"D3","guide":"D7","healer":"E4"}
	if b.flags.get("beacon_lit",false):
		priorities.healer="D7"
	var cart = b.p.kind(id)=="cart"
	var aim = Pack.coord(priorities[id] if stage=="granary" else ("L9" if cart else "K5"))
	for v in area.costs:
		var score = -Battle.distance(aim,v)*4-area.costs[v]*0.1
		if stage=="granary" and (id=="leader" or (id=="rider" and (b.turn<=3 or "guide" in b.units))):
			score -= Battle.distance(aim,v)*1000
		if stage=="banner" and not cart and id!="leader" and v.y==4:
			score -= 180 if v.x>=9 else 20
		if stage=="banner" and v==aim and (cart or id=="leader"):
			score += 2000
		if stage=="banner" and v.y==8 and not cart:
			score-=200
		if stage=="banner" and escape and id=="leader" and v==aim:
			continue
		var value = 0
		var action = "wait"
		var victim = ""
		if b.can_drink(id) and b.units[id].hp<12:
			value = 98
			action = "potion"
		for other in b.targets(id,v):
			var ally = b.units[other].ai==""
			var n = 60+mini(15,b.p.stats(other).hp-b.units[other].hp) if ally else 50+b.forecast(id,v,other)[0]+(30 if b.units[other].hp<=b.forecast(id,v,other)[0] else 0)
			if ally and other == ("rider" if "guide" in b.units else "leader") and b.units[other].hp<26:
				n+=55
			if n>value:
				value=n
				action="heal" if ally else "attack"
				victim=other
		var hit = b.skill_targets(id,v)
		if not hit.is_empty() and ((hit.size()>=2 and value<100) or value==0):
			action="skill"
			victim=""
			value = 45+12*hit.size()
		if score+value>high:
			high=score+value
			best=[v,action,victim]
	if not best.is_empty():
		check(b.act(id,best[0],best[1],best[2]),[id,b.turn,best])

func complete(b,escape):
	for i in 12:
		var ids = ["families","elders","children","leader","rider","archer","guide","healer"]
		for id in ids:
			if b.available(id) and (escape or b.p.kind(id)!="cart"):
				play(b,id,escape)
		if b.outcome=="":
			end(b)
		if b.outcome!="":
			break
		if b.turn == 3:
			check(archive.save(b,"test"),"save")
			var recovered = archive.load_slot(base,"test")
			check(recovered!=null and recovered.units==b.units and recovered.stores==b.stores and recovered.evacuated==b.evacuated and recovered.p.loadout==b.p.loadout,"cross stage restore")
	if b.outcome!="win":
		print(b.history)
		print(b.logbook)
	print(b.p.battle.name," ",b.turn," ",b.outcome," ",b.flags)
	check(b.outcome=="win",b.p.battle.id)

func _initialize():
	archive.save_prefix="test_campaign_"
	check(base.read("res://packs/river/pack.json")=="","read")
	for lit in [false,true]:
		var granary = crossing(lit)
		check(granary!=null and granary.level==2,"next")
		check(granary.battle.allies.has("guide")==lit and granary.battle.map[4][7]==("G" if lit else "#"),"gate and guide")
		var state = granary.loadout.duplicate(true)
		state.gear = {"leader":"mirror","archer":"boots"}
		var equipped = granary.instance("granary",state)
		check(equipped.stats("leader").def==7 and equipped.stats("archer").move==4 and equipped.stats("leader").hp==36,"gear growth")
		var defense = Battle.new(equipped)
		complete(defense,false)
		check(defense.stores.size()==(2 if lit else 1),"both warehouse outcomes covered")
		if defense.outcome!="win":
			continue
		var final = defense.next_pack()
		check(final.level==3 and final.battle.allies.has("guide"),"late guide")
		for escape in [true,false]:
			state = final.loadout.duplicate(true)
			state.gear.rider = "seal"
			for id in final.officers():
				state.jobs[id]="offense"
			var b = Battle.new(final.instance("banner",state))
			check(b.p.stats("rider").atk==21,"promotion")
			check(b.potions == int(defense.stores.size()==2),"potion bonus")
			complete(b,escape)
			check(b.flags.get("escaped",false)==escape,"correct ending")
			check(b.next_pack()==null,"end of chapter")
	print("Campaign: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
