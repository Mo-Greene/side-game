extends RefCounted

# Classic 16-bit Koei Sangokushi style pixel units (48x48) & dithered terrain tiles (48x48).
const POSES = ["idle","stride","push","ready","strike","hurt","cast"]

# 3.5-head proportioned classic warrior body (24x36 logical pixels)
const WARRIOR = [
"          kkkk          ",
"         khhggk         ",
"        kccggcck        ",
"        kcccccck        ",
"        kskffksk        ",
"        kkfkkfkk        ",
"         kffffk         ",
"        kskddksk        ",
"      kkkccggcckkk      ",
"     kcllcggggcllck     ",
"    kclccccggcccclck    ",
"    kcckccggggcckcck    ",
"    ksskccggggcckssk    ",
"    kffkccggggcckffk    ",
"     kk kccggcck kk     ",
"        kggggggk        ",
"       kcccrrccck       ",
"       kclccccsck       ",
"      kclccggccsck      ",
"      kccckggkccck      ",
"      ksssk  ksssk      ",
"       kwwk  kwwk       ",
"       kbbk  kbbk       ",
"       kbbk  kbbk       ",
"      kbbbk  kbbbk      ",
"      kkkkk  kkkkk      "
]

const WARRIOR_RUN_A = [
"      ksssk   ksssk     ",
"     kwwk      kwwk     ",
"    kbbk        kbbk    ",
"   kbbbk        kbbk    ",
"   kkkkk        kkkk    "
]

const WARRIOR_RUN_B = [
"        kssskksssk      ",
"        kwwk kwwk       ",
"       kbbk   kbbk      ",
"       kbbk   kbbbk     ",
"       kkkk   kkkkk     "
]

const MOUNT = [
"                  k  k    ",
"                 kbkkbk   ",
"               kkbwwbbk   ",
"              kbbbbbbfbk  ",
"            kkkbwbkwwbbk  ",
"    kkkkkkkkggkbwbbggbbk  ",
"   kbbbbbbggrrgbbbbbkggk  ",
"  kbbbbbbggrrrggbbbbk kk  ",
" kwwbbbbbgggrrggbbbk      ",
" kbkbbbbbbgggggbbbbk      ",
" k kbbbbwwwwwwbbbbbk      ",
"    kbbwk    kbbwk kbk    ",
"    kbbk      kbbk  kkk   ",
"   kbbk        kbbk       ",
"   kkkk        kkkk       "
]

const MOUNT_GALLOP = [
"   kbbwk      kbbwk  kbk  ",
"  kbbk         kbbk   kbk ",
" kbbk           kbbk  kkk ",
" kkkk           kkkk      "
]

const WAGON = [
"        kkkkkk          ",
"      kkggggggkk        ",
"     kggggggggggk       ",
"    kgffgggggghghk      ",
"    kgffgggggghghk      ",
"   kbbbbbbbbbbbbbbk     ",
"   kggghhgggghhgggk     ",
"   kbbwwwwwwwwwwbbk     ",
"  kggbkkkkggggkkkkggkk  ",
"  kkkkghggkkkkghggkkkk  ",
"   khhwbbgkkhhwbbgk     ",
"   kggbgghkkggbgghk     ",
"    kkkkk    kkkkk      "
]

static func _paint(im: Image, rows: Array, x: int, y: int, pal: Dictionary):
	var w = im.get_width()
	var h = im.get_height()
	for j in rows.size():
		var py = y + j
		if py < 0 or py >= h:
			continue
		var row: String = rows[j]
		for i in row.length():
			var px = x + i
			if px < 0 or px >= w:
				continue
			var key = row[i]
			if key != " " and key in pal:
				im.set_pixel(px, py, Color(pal[key]))

static func _draw_warrior(im: Image, pal: Dictionary, x0: int, y0: int, pose: String):
	var lean = {"ready": -1, "hurt": -2, "strike": 2, "cast": 1}.get(pose, 0)
	var crouch = int(pose in ["ready", "hurt", "push"])
	var head = WARRIOR.slice(0, 8)
	var torso = WARRIOR.slice(8, 20)
	var legs = WARRIOR.slice(20)
	if pose in ["stride", "strike", "ready"]:
		legs = WARRIOR_RUN_A
	elif pose == "push":
		legs = WARRIOR_RUN_B
	_paint(im, head, x0 + lean, y0 + crouch, pal)
	_paint(im, torso, x0 + signi(lean), y0 + 8 + crouch, pal)
	_paint(im, legs, x0, y0 + 20 + crouch, pal)

static func unit(kind, enemy, pose="idle", tier=1):
	var im = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	# Classic KOEI 16-bit palette: deep Wei navy vs warm crimson/ochre enemy, realistic steel & leather.
	var pal = {
		"k": "12100e", "b": "4a3425", "w": "7a5438", "d": "9e724e",
		"f": "e8bd8e", "h": "b88b5a", "g": "c7a048", "s": "2b3847",
		"r": "9e2b20", "c": "264c82", "l": "5989c4", "m": "e6eef5", "n": "94a6b5"
	}
	if enemy:
		pal.merge({"c": "9e351c", "l": "d66b38", "s": "4a2015", "r": "d9a13b", "g": "cfa042"}, true)
	if kind == "medic":
		pal.merge({"c": "d8d0bc", "l": "f2ecdc", "s": "7d7564", "g": "b59246", "r": "3c6c8c" if not enemy else "8c2f24"}, true)
	if tier >= 2:
		pal["g"] = "f2cd60"
		pal["l"] = "7eb2ec" if not enemy and kind != "medic" else ("f08c4b" if enemy else "fff8e6")
	if tier >= 3:
		pal["g"] = "ffe484"
		pal["r"] = "e03b2a" if not enemy else "ffd257"
	var armed = pose not in ["ready", "strike", "cast"]
	if kind == "cart":
		var w = WAGON.duplicate()
		if pose == "push":
			_paint(im, w, 12, 21, pal)
		else:
			_paint(im, w, 12, 20, pal)
	elif kind == "horse":
		_draw_warrior(im, pal, 11, 4, pose)
		_paint(im, MOUNT.slice(0, 11), 9, 21, pal)
		var mlegs = MOUNT_GALLOP if pose in ["stride", "strike", "push"] else MOUNT.slice(11)
		_paint(im, mlegs, 9, 32, pal)
		if armed:
			# Steel polearm / glaive
			_paint(im, [
				"   kk  ",
				"  kmmk ",
				" kmmnk ",
				" kmngk ",
				"  kggk ",
				"  krrk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk ",
				"   kwk "
			], 32, 4, pal)
	else:
		_draw_warrior(im, pal, 11, 13, pose)
		if kind == "bow":
			if armed:
				# Crossbow / composite bow in dark wood & steel
				_paint(im, [
					" kggk   ",
					" kwwgk  ",
					" k kwk  ",
					" k  kwk ",
					" k  kwk ",
					" kmmnwk ",
					" kwwwgg ",
					" k  kwk ",
					" k  kwk ",
					" k kwk  ",
					" kwwgk  ",
					" kggk   "
				], 30, 20, pal)
			# Quiver on back
			_paint(im, ["krrk", "kwwk", "kbbk"], 10, 18, pal)
		elif kind == "medic":
			if armed:
				# Feather fan / jade staff
				_paint(im, [
					"  kkkk ",
					" kmmmmk",
					" kmllmk",
					"  kggk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk ",
					"   kwk "
				], 32, 18, pal)
		else:
			if armed:
				# Classic JoJo-den curved steel sabre (환수도) held up + round shield
				_paint(im, [
					"    kk ",
					"   kmmk",
					"  kmmnk",
					"  kmmnk",
					" kmmnk ",
					" kmmnk ",
					" kmnk  ",
					" kggk  ",
					"  kwk  "
				], 32, 14, pal)
			# Round iron/wood shield on left arm
			_paint(im, [
				"  kkkk  ",
				" kgllgk ",
				" kgccgk ",
				" kgcggk ",
				" kgccgk ",
				"  kggk  ",
				"   kk   "
			], 9, 24, pal)
	# Promoted class insignia: crimson/gold helmet crest (tier 2+) & golden cape/crown (tier 3)
	if kind != "cart" and tier >= 2:
		var hy = 2 if kind == "horse" else 11
		var lean = {"ready": -1, "hurt": -2, "strike": 2, "cast": 1}.get(pose, 0)
		var crouch = int(pose in ["ready", "hurt", "push"])
		_paint(im, [
			"  krrk ",
			" krggrk",
			"  kggk "
		], 19 + lean, hy + crouch, pal)
		if tier >= 3:
			_paint(im, [
				" kggggk",
				"krgmmgrk",
				" kggggk"
			], 19 + lean, hy - 1 + crouch, pal)
			_paint(im, [
				"kggk",
				"krrk",
				"krrk",
				"kggk"
			], 12 + lean, hy + 12 + crouch, pal)
	elif kind == "cart" and tier >= 2:
		_paint(im, [
			" kggggk ",
			"kgrrrrgk",
			" kggggk "
		], 20, 16, pal)
	return ImageTexture.create_from_image(im)

# Deterministic 2D hash noise for realistic Koei-style organic dithered grass/dirt/forest tiles.
static func _h(x: int, y: int, s: int) -> float:
	var n = (x * 374761393 + y * 668265263 + s * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

static func tile(symbol, seed_value):
	var sz = 48
	var im = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var s = int(seed_value) * 97 + 31
	var river = symbol in ["~", "w", "="]
	for y in sz:
		for x in sz:
			# Multi-octave organic pixel noise (matches reference Koei grass/dirt grain)
			@warning_ignore("integer_division")
			var macro = _h(x / 6, y / 6, s + 3)
			@warning_ignore("integer_division")
			var mid = _h(x / 3, y / 3, s + 11)
			var fine = _h(x, y, s + 29)
			var v = macro * 0.42 + mid * 0.33 + fine * 0.25
			var col: Color
			if river:
				col = Color("1f4661").lerp(Color("346a87"), v)
				if fine > 0.90 and (y % 4 == 0):
					col = col.lightened(0.24)
			elif symbol == "T":
				# Deep moss-forest ground matching reference upper-right woods
				col = Color("1d340d").lerp(Color("3e6018"), v)
				if fine < 0.22:
					col = col.darkened(0.22)
			elif symbol in ["r", "s"]:
				# Packed earth / fortress courtyard dirt matching reference center
				col = Color("7c6e53").lerp(Color("a39574"), v)
				if fine > 0.88:
					col = Color("b5a785")
				elif fine < 0.14:
					col = Color("665a43")
			elif symbol == "p":
				# Golden-olive harvest field
				col = Color("6b6928").lerp(Color("9c933c"), v)
				if (x + y * 2) % 5 == 0 and fine > 0.55:
					col = Color("b8aa4d")
			else:
				# Classic JoJo-den dense olive-green battlefield grass (reference image exact tone)
				col = Color("3c5a14").lerp(Color("6c8d24"), v)
				if fine > 0.86:
					col = col.lightened(0.10)
				elif fine < 0.18:
					col = col.darkened(0.16)
			im.set_pixel(x, y, col)
	if symbol == "w":
		var rng = RandomNumberGenerator.new()
		rng.seed = s + 501
		for i in 18:
			var rx = rng.randi_range(2, sz - 8)
			var ry = rng.randi_range(4, sz - 6)
			im.fill_rect(Rect2i(rx, ry, 5, 3), Color("284c59"))
			im.fill_rect(Rect2i(rx + 1, ry, 3, 2), Color("9e9373"))
	elif symbol == "=":
		im.fill_rect(Rect2i(0, 6, sz, sz - 12), Color("3c2b1e"))
		for x in range(0, sz, 6):
			im.fill_rect(Rect2i(x, 8, 5, sz - 16), Color("8c663e"))
			im.fill_rect(Rect2i(x, 8, 1, sz - 16), Color("b58c59"))
			im.fill_rect(Rect2i(x + 4, 8, 1, sz - 16), Color("593f26"))
		for ry in [6, sz - 9]:
			im.fill_rect(Rect2i(0, ry, sz, 3), Color("4f3622"))
			im.fill_rect(Rect2i(0, ry, sz, 1), Color("bd9560"))
	return ImageTexture.create_from_image(im)
