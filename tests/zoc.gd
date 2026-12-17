extends SceneTree

# Dedicated tests for bidirectional Zone of Control (ZoC), cliffs, statuses, and ignore_zoc.
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")

var checks = 0
var failed = 0

func check(ok: bool, msg: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL [ZoC] ", msg)

func _base_pack(zoc_exit_allowed: bool = true) -> Pack:
	var d = {
		"schema": 2,
		"id": "zoc_test",
		"version": "1.0.0",
		"title": "ZoC Test",
		"start": "stage1",
		"rules": {"zoc": true, "zoc_exit_allowed": zoc_exit_allowed, "rng_combat": false, "weather": false, "terrain_affinity": false},
		"terrain": {
			".": {"name": "평지", "cost": 1, "def": 0},
			"_": {"name": "외곽", "cost": null, "def": 0, "screen": 8}
		},
		"items": {
			"red_hare": {"name": "적토마", "slot": "relic", "move": 1, "effects": ["ignore_zoc"]}
		},
		"classes": {
			"spear": {"hp": 30, "mp": 10, "atk": 12, "def": 5, "move": 3, "range": [1, 1]},
			"horse": {"hp": 28, "mp": 10, "atk": 14, "def": 3, "move": 5, "range": [1, 1]},
			"cart": {"hp": 20, "mp": 0, "atk": 0, "def": 2, "move": 3, "range": null}
		},
		"actors": {
			"ally_horse": {"name": "아군기병", "class": "horse"},
			"ally_spear": {"name": "아군창병", "class": "spear"},
			"ally_cart": {"name": "수레", "class": "cart"},
			"enemy_spear": {"name": "적창병", "class": "spear"},
			"enemy_horse": {"name": "적기병", "class": "horse"}
		},
		"battles": [{
			"id": "stage1",
			"name": "ZoC Test",
			"limit": 10,
			"map": [
				".........",
				".........",
				".........",
				".........",
				"........."
			],
			"heights": [
				"000000000",
				"000000000",
				"000000000",
				"000000000",
				"000000000"
			],
			"allies": {"ally_horse": "B3", "ally_spear": "D3", "ally_cart": "A3"},
			"enemies": [
				{"actor": "enemy_spear", "at": "E3", "ai": "hold"},
				{"actor": "enemy_horse", "at": "G3", "ai": "chase"}
			],
			"loseOnDeath": ["ally_spear"],
			"win": {"type": "rout", "actor": "ally_spear"},
			"intro": [],
			"events": [],
			"outros": [{"lines": [["ally_spear", "승리"]]}],
			"next": null
		}]
	}
	var p = Pack.new()
	var err = p.validate(d)
	check(err == "", "pack validate: " + err)
	return p

func _initialize():
	# 1. Ally blocked by enemy ZoC on narrow bridge-like corridor
	var p = _base_pack(true)
	var b = Battle.new(p)
	# Place ally_horse at B3, enemy_spear at D3, remove ally_spear temporarily to isolate
	b.units.ally_spear.pos = Pack.coord("A1")
	b.units.enemy_spear.pos = Pack.coord("D3")
	b.units.enemy_horse.pos = Pack.coord("I5")
	# Put enemy ZoC wall across column D using two enemies at D2 and D4? Better: test single enemy at D3:
	# Moving from B3 (x=1,y=2) -> C3 (x=2,y=2) enters D3's ZoC, so C3 must be in zoc_stops.
	var area = b.paths("ally_horse")
	check(Pack.coord("C3") in area.costs, "can enter enemy ZoC tile C3")
	check(Pack.coord("C3") in area.zoc_stops, "C3 is flagged as ZoC stop")
	# Verify strict corridor: block rows 1,2,4,5 by setting void or testing direct pass-through
	var d2 = p.data.duplicate(true)
	d2.battles[0].map = [
		"_________",
		"_________",
		".........",
		".........",
		"_________"
	]
	d2.battles[0].allies = {"ally_horse": "B3", "ally_spear": "A4", "ally_cart": "A3"}
	d2.battles[0].enemies = [
		{"actor": "enemy_spear", "at": "D3", "ai": "hold"},
		{"actor": "enemy_horse", "at": "H3", "ai": "chase"}
	]
	var p2 = Pack.new()
	check(p2.validate(d2) == "", "corridor pack valid")
	var b2 = Battle.new(p2)
	# From B3 (move 5), enemy_spear is at D3 -> ZoC covers C3, D4, E3.
	# Going B3->C3 stops at C3; going B3->B4->C4->D4 stops at D4 (adjacent to D3).
	# Therefore E4 (x=4,y=3) is unreachable in 1 turn despite move 5 (cost would be 4 without ZoC)!
	var corr_area = b2.paths("ally_horse")
	check(Pack.coord("C3") in corr_area.costs and Pack.coord("D4") in corr_area.costs, "corridor ZoC tiles reachable")
	check(not Pack.coord("E4") in corr_area.costs and not Pack.coord("E3") in corr_area.costs, "cannot pass through enemy ZoC to E4/E3")

	# 2. Enemy blocked by ally ZoC (bidirectional!)
	# Place enemy_horse at G3 (move 5), ally_spear at E3 -> ally ZoC covers F3, E4, D3.
	b2.units.enemy_spear.pos = Pack.coord("I4")
	b2.units.ally_spear.pos = Pack.coord("E3")
	b2.units.ally_horse.pos = Pack.coord("A4")
	b2.units.enemy_horse.pos = Pack.coord("G3")
	var e_area = b2.paths("enemy_horse")
	check(Pack.coord("F3") in e_area.costs and Pack.coord("F3") in e_area.zoc_stops, "enemy stops at ally ZoC F3")
	check(not Pack.coord("D4") in e_area.costs and not Pack.coord("D3") in e_area.costs, "enemy cannot bypass ally ZoC to D4/D3")
	var e_plan = b2.plan("enemy_horse")
	check(e_plan[0] in e_area.costs, "enemy AI plan respects ally ZoC")

	# 3. Ignore ZoC relic (적토마) allows bypassing enemy ZoC
	b2.units.ally_spear.pos = Pack.coord("A4")
	b2.units.ally_horse.pos = Pack.coord("B3")
	b2.units.enemy_spear.pos = Pack.coord("D3")
	p2.campaign.grant_item("red_hare")
	check(p2.campaign.equip(p2.data, "ally_horse", "red_hare"), "equip red_hare")
	p2.refresh_stats()
	var hare_area = b2.paths("ally_horse")
	check(Pack.coord("E4") in hare_area.costs and Pack.coord("F3") in hare_area.costs, "ignore_zoc relic breaks through enemy ZoC")

	# 4. Cart and confused unit do NOT exert ZoC
	b2.units.ally_spear.pos = Pack.coord("A4")
	b2.units.ally_cart.pos = Pack.coord("E3")
	b2.units.enemy_horse.pos = Pack.coord("G3")
	var cart_pass = b2.paths("enemy_horse")
	check(Pack.coord("D4") in cart_pass.costs, "cart does not exert ZoC")
	b2.units.ally_cart.pos = Pack.coord("A3")
	b2.units.ally_spear.pos = Pack.coord("E3")
	b2.apply_status("ally_spear", "confused", 2)
	var conf_pass = b2.paths("enemy_horse")
	check(Pack.coord("D4") in conf_pass.costs, "confused unit does not exert ZoC")

	# 5. Cliff (height diff >= 2) blocks ZoC projection
	var d3 = d2.duplicate(true)
	d3.battles[0].heights = [
		"000000000",
		"000000000",
		"000200000",
		"000000000",
		"000000000"
	]
	var p3 = Pack.new()
	check(p3.validate(d3) == "", "cliff pack valid")
	var b3 = Battle.new(p3)
	# enemy_spear is on D3 height 2; D4 is height 0 (diff 2 = cliff) -> D4 has no ZoC from D3!
	var cliff_area = b3.paths("ally_horse")
	check(not Pack.coord("D4") in cliff_area.zoc_stops, "cliff breaks ZoC onto D4")
	check(Pack.coord("E4") in cliff_area.costs, "can move past cliffside enemy along bottom row")

	# 6. ZoC exit mode: JoJo original (exit allowed) vs Strict (exit blocked)
	var p_open = _base_pack(true)
	var b_open = Battle.new(p_open)
	# ally_spear starts at D3 adjacent to enemy_spear at E3 (already in enemy ZoC); C3 and D1 are empty
	var open_area = b_open.paths("ally_spear")
	check(Pack.coord("C3") in open_area.costs and Pack.coord("D1") in open_area.costs, "JoJo mode allows disengaging from ZoC")

	var p_strict = _base_pack(false)
	var b_strict = Battle.new(p_strict)
	var strict_area = b_strict.paths("ally_spear")
	check(strict_area.costs.size() == 1 and Pack.coord("D3") in strict_area.costs, "strict mode locks unit inside enemy ZoC")

	print("ZoC: ", checks, " checks, ", failed, " failures")
	quit(1 if failed else 0)
