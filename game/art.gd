extends RefCounted

# Classic 1998 KOEI Sangokushi Sousouden (조조전) 48x48 pixel sprites & dithered terrain tiles.
const POSES = ["idle","stride","push","ready","strike","hurt","cast"]

# 3/4 angled classic SD (~2.8 head) sprites matching KOEI JoJo-den proportions:
# Large expressive helmet/head, broad armored shoulders, clear curved sabre/crossbow/halberd/fan,
# strong 3-tone shading, and crisp 1px dark ink outline.

const HEAD_INFANTRY = [
"     ggggg      ",
"    gGgggGg     ",
"   cccCCCccc    ",
"  ccCCcccCCcc   ",
"  cgggggggggc   ",
"  ssffffffffs   ",
"  sffkfffkffs   ",
"  sffhfffhffs   ",
"   sffhhhffs    ",
"    sddddds     "
]

const HEAD_LORD = [
"      rrr       ",
"    rrRRRrr     ",
"    gGgggGg     ",
"   gGGgggGGg    ",
"  ggggGGGGggg   ",
"  gGgggggggGg   ",
"  ssffffffffs   ",
"  sffkfffkffs   ",
"  sffhfffhffs   ",
"   sffdddffs    ",
"    sddkdds     "
]

const HEAD_BOW = [
"    bbbbbbb     ",
"   bbWWWWWbb    ",
"  bbWWWWWWWbb   ",
"  bgggggggggb   ",
"  ssffffffffs   ",
"  sffkfffkffs   ",
"  sffhfffhffs   ",
"   sffhhhffs    ",
"    sddddds     "
]

const HEAD_STRATEGIST = [
"     sssss      ",
"    ssSSSss     ",
"    sSSSSSs     ",
"   ssgggggss    ",
"   sffffffffs   ",
"   sffkffkffs   ",
"   sffhffhffs   ",
"    sffhhffs    ",
"     sdddds     "
]

const TORSO_ARMOR = [
"   ccCCgggCCcc  ",
"  cCCcGGgGGcCCc ",
"  cCccgGGGgccCc ",
"  ssccgGGGgccss ",
"   sccGGGGGccs  ",
"   sgggggggggs  ",
"   sCCcrrrCCcs  ",
"  scCCcrRrCCccs ",
"  scccgGGGgcccs ",
"  sCCcgggggcCCs ",
"  sccsgggggsccs "
]

const TORSO_LORD = [
"  rrgGGgggGGgrr ",
" rRRgGGGGGgGGRRr",
" rRggGGrrrGGggRr",
" rRggGgrRrgGggRr",
"  rgggGGGGGgggr ",
"  rgggggggggggr ",
"  rgGGgrrrGGggr ",
"  rgGggRRRggGgr ",
"  rgggGGGGGgggr ",
"  rGGgggggggGGr ",
"  rggsgGGGgsggr "
]

const TORSO_ROBE = [
"    ccCCgCCcc   ",
"   cCCCcgcCCCc  ",
"  cCCCccgccCCCc ",
"  cCCcccgcccCCc ",
"  cCCcgggggcCCc ",
"  cCCccgrgccCCc ",
"  cCCccgrgccCCc ",
"  cCCccgggccCCc ",
"  cCCcccgcccCCc ",
"  scCCccgccCCcs ",
"  sscCCCcCCCcss ",
"   ssCCCCCCCss  "
]

const LEGS_STAND = [
"   sccs   sccs  ",
"   sWWs   sWWs  ",
"   sbbbs  sbbbs ",
"  sbbbbbs sbbbbs",
"  ssssss  ssssss"
]

const LEGS_STRIDE_A = [
"  sccs     sccs ",
"  sWWs     sWWs ",
" sbbbs      sbbbs",
" sbbbbbs    sbbbs",
" ssssss     sssss"
]

const LEGS_STRIDE_B = [
"    sccs sccs   ",
"    sWWs sWWs   ",
"   sbbbs  sbbbs ",
"   sbbbbs sbbbbs",
"   sssss  ssssss"
]

const SABRE_UP = [
"       MM ",
"      MMm ",
"     MMmm ",
"    MMmm  ",
"   MMmm   ",
"   Mmm    ",
"  Mmn     ",
" gGg      ",
"  bb      ",
"  bb      "
]

const SABRE_SLASH = [
"          MM  ",
"        MMMMm ",
"      MMMMmm  ",
"    MMMmmm    ",
"  gGmmn       ",
"  bb          "
]

const SHIELD_ROUND = [
"  gggg  ",
" gGCCCg ",
" gCCGCg ",
" gCCGCg ",
" gGCCCg ",
"  gggg  "
]

const CROSSBOW = [
"    gg       ",
"   gWWg  MM  ",
"  gWbbWgMMm  ",
" gWbbbbMMmmg ",
" gbbbbbbbbgg ",
"  gWbbWg     ",
"   gWWg      ",
"    gg       "
]

const FEATHER_FAN = [
"   MMMM  ",
"  MMmmMM ",
"  MMmMMM ",
"   mMMm  ",
"    gG   ",
"    bb   ",
"    bb   "
]

const HORSE_BODY = [
"                       bb   bb  ",
"                      bWWb bWWb ",
"                     bWWWWWWWWb ",
"                    bWWkWWWWWWb ",
"                   bWWWWWWWWWWb ",
"                  bWWWWWbbWWWWb ",
"      bbbbbbbbbbbbWWWWbgGGgWWb  ",
"    bbWWWWWWWWWWWWWWWbbgGGgbb   ",
"   bWWWWWWWWWWWWWWWWWWbbggb     ",
"  bWWWWWWggggggggWWWWWWb        ",
"  bWWWWWgGGrrrrGGgWWWWWWb       ",
" bWWWWWgGGrRRRRrGGgWWWWWWb      ",
" bWbbWWgGGrrrrrrGGgWWWWWWb      ",
" bbb bWWggggggggggWWWWWWWb      ",
" bb  bWWWWWWWWWWWWWWWWWWb       ",
"     bWWbbbWWWWWWWWbbbWWb       "
]

const HORSE_LEGS_IDLE = [
"     bWWb  bWWb   bWWb  bWWb    ",
"     bWWb   bWWb  bWWb  bWWb    ",
"     bbb    bbb   bbb   bbb     ",
"     sss    sss   sss   sss     "
]

const HORSE_LEGS_RUN = [
"    bWWb   bWWb    bWWb   bWWb  ",
"   bWWb     bWWb    bWWb   bWWb ",
"  bbb       bbb      bbb    bbb ",
"  sss       sss      sss    sss "
]

const HALBERD = [
"    MM    ",
"   MMMm   ",
"  MMmmMm  ",
"  Mmn MMm ",
"   gGgmm  ",
"   rRr    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    ",
"    bW    "
]

const CATAPULT = [
"         bbbb        ",
"        bWWWWb       ",
"       bWWggWWb      ",
"      bWWb  bWWb     ",
"     bWWb    bWWb    ",
"   bbbbbbbbbbbbbbbb  ",
"  bWWWWWWWWWWWWWWWWb ",
"  bWWgGGgWWWWgGGgWWb ",
"  bbbbbbbbbbbbbbbbbb ",
"   bWWb        bWWb  ",
"  bWggWb      bWggWb ",
"  bWgGWb      bWgGWb ",
"   bWWb        bWWb  ",
"    bb          bb   "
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

static func _outline(im: Image, ink: Color):
	var w = im.get_width()
	var h = im.get_height()
	var pts = []
	for y in h:
		for x in w:
			if im.get_pixel(x, y).a > 0.05:
				continue
			var hit = false
			if x > 0 and im.get_pixel(x - 1, y).a > 0.5:
				hit = true
			elif x + 1 < w and im.get_pixel(x + 1, y).a > 0.5:
				hit = true
			elif y > 0 and im.get_pixel(x, y - 1).a > 0.5:
				hit = true
			elif y + 1 < h and im.get_pixel(x, y + 1).a > 0.5:
				hit = true
			if hit:
				pts.append(Vector2i(x, y))
	for p in pts:
		im.set_pixel(p.x, p.y, ink)

static var _base_cache = {}

static func _load_base_unit(kind: String, enemy: bool) -> Image:
	var key = ("e_" if enemy else "a_") + kind
	if key in _base_cache:
		return _base_cache[key]
	var res_path = "res://art/units/" + key + ".png"
	var im: Image = null
	if ResourceLoader.exists(res_path):
		var tex = load(res_path)
		if tex is Texture2D:
			im = tex.get_image()
	if im == null:
		var abs_path = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var raw = Image.new()
			if raw.load(abs_path) == OK and not raw.is_empty():
				im = raw
	_base_cache[key] = im
	return im

static func _styled_unit(base: Image, pose: String, tier: int) -> Texture2D:
	var w = base.get_width()
	var h = base.get_height()
	var im = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var dx = {"ready": -1, "hurt": -2, "strike": 2, "cast": 1, "stride": 1, "push": -1}.get(pose, 0)
	var dy = {"ready": 1, "hurt": 1, "push": 1, "stride": -1, "cast": -1}.get(pose, 0)
	im.blit_rect(base, Rect2i(0, 0, w, h), Vector2i(dx, dy))
	if tier >= 2:
		# Classic 16-bit promotion star badge (48x48 pixel grid aligned)
		var gold = Color("e8c45a")
		var rim = Color("14100d")
		var count = 2 if tier >= 3 else 1
		for s in count:
			var sx = w - 6 - s * 6
			var sy = 5
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					var d = absi(ox) + absi(oy)
					if d == 2:
						im.set_pixel(sx + ox, sy + oy, rim)
					elif d <= 1:
						im.set_pixel(sx + ox, sy + oy, gold)
	return ImageTexture.create_from_image(im)

static func unit(kind, enemy, pose="idle", tier=1):
	var base = _load_base_unit(str(kind), bool(enemy))
	if base != null:
		return _styled_unit(base, str(pose), int(tier))
	var im = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	# Classic KOEI JoJo-den 16-bit palette: rich Wei royal blue vs enemy crimson/ochre, warm gold & steel.
	var pal = {
		"k": "1c1410", "s": "2b2420", "S": "4a413b",
		"b": "5c3c24", "W": "966840", "d": "a67852",
		"f": "f2c696", "h": "c99563",
		"g": "c99738", "G": "f5d269",
		"r": "a62b1f", "R": "e04b36",
		"c": "234d8c", "C": "5087cc",
		"m": "a8bac9", "M": "eff6fc", "n": "687a8a"
	}
	if enemy:
		pal.merge({
			"c": "9e321a", "C": "de6a37",
			"r": "c78e28", "R": "f2c249",
			"g": "ba8b34", "G": "ebd06a"
		}, true)
	if kind == "medic":
		pal.merge({
			"c": "cfc7b4", "C": "f4eee0",
			"r": "2f668c" if not enemy else "9e2b20",
			"R": "589ac4" if not enemy else "d9533f"
		}, true)
	if kind == "lord":
		pal.merge({
			"c": "8c2218" if not enemy else "4d225e",
			"C": "c93e2e" if not enemy else "83429c",
			"r": "a8261b" if not enemy else "b88022",
			"R": "e84635" if not enemy else "f0bc42",
			"g": "d6a136", "G": "ffe484"
		}, true)
	if tier >= 2:
		pal["g"] = "dba73d"
		pal["G"] = "ffe585"
	if tier >= 3:
		pal["G"] = "fff0a8"
		pal["R"] = "ff5c42" if not enemy else "ffd859"

	var lean = {"ready": -1, "hurt": -2, "strike": 2, "cast": 1}.get(pose, 0)
	var crouch = int(pose in ["ready", "hurt", "push"])
	var legs = LEGS_STAND
	if pose in ["stride", "strike", "ready"]:
		legs = LEGS_STRIDE_A
	elif pose == "push":
		legs = LEGS_STRIDE_B

	if kind == "cart":
		var cy = 17 + int(pose == "push")
		_paint(im, CATAPULT, 13, cy, pal)
		if tier >= 2:
			_paint(im, [" gGGg ", "gGRRGg", " gGGg "], 20, cy - 3, pal)
	elif kind == "horse":
		# 3/4 mounted cavalry matching KOEI JoJo-den horsemen
		var hx = 7 + signi(lean)
		var hy = 20 + crouch
		_paint(im, HORSE_BODY, hx, hy, pal)
		_paint(im, HORSE_LEGS_RUN if pose in ["stride", "strike", "push"] else HORSE_LEGS_IDLE, hx, hy + 16, pal)
		# Rider seated cleanly in saddle
		var rx = 14 + lean
		var ry = 6 + crouch
		_paint(im, TORSO_ARMOR.slice(0, 8), rx, ry + 9, pal)
		_paint(im, HEAD_INFANTRY, rx, ry, pal)
		# Prominent red/gold helmet plume for cavalry & promoted tiers
		_paint(im, [" rRRr ", "rrRRrr"], rx + 5, ry - 2, pal)
		if tier >= 2:
			_paint(im, [" gGGg ", "gGRRGg"], rx + 5, ry - 3, pal)
		if tier >= 3:
			_paint(im, ["rR", "rR", "rR", "rR", "rr"], rx - 1, ry + 10, pal)
		# Long steel polearm / glaive held upright or thrust forward
		var wx = 33 + (3 if pose == "strike" else 0)
		_paint(im, HALBERD, wx, 4 + crouch, pal)
	elif kind == "lord":
		var lx = 15 + lean
		var ly = 9 + crouch
		# Flowing crimson cape behind shoulders
		_paint(im, [
			"  rR",
			" rRR",
			" rRR",
			"rrRR",
			"rrRR",
			"rrRR",
			"rRRR",
			"rRRr",
			"rRRr",
			"rrrr"
		], lx - 2, ly + 11, pal)
		_paint(im, legs, lx, ly + 22, pal)
		_paint(im, TORSO_LORD, lx, ly + 11, pal)
		_paint(im, HEAD_LORD, lx, ly, pal)
		if tier >= 2:
			_paint(im, [" gGGg ", "gGRRGg"], lx + 5, ly - 2, pal)
		if tier >= 3:
			_paint(im, [" gGggGg ", "gGRMMRGg"], lx + 4, ly - 3, pal)
		# Lord's curved sabre held forward & golden shield
		if pose == "strike":
			_paint(im, SABRE_SLASH, lx + 12, ly + 12, pal)
		else:
			_paint(im, SABRE_UP, lx + 12, ly + 6, pal)
		_paint(im, SHIELD_ROUND, lx - 3, ly + 14, pal)
	elif kind == "bow":
		var bx = 14 + lean
		var by = 11 + crouch
		# Quiver on back
		_paint(im, ["rRr", "bWb", "bWb", "bbb"], bx - 1, by + 10, pal)
		_paint(im, legs, bx, by + 21, pal)
		_paint(im, TORSO_ARMOR, bx, by + 10, pal)
		_paint(im, HEAD_BOW, bx, by, pal)
		if tier >= 2:
			_paint(im, [" rRRr ", " gGGg "], bx + 5, by - 2, pal)
		if tier >= 3:
			_paint(im, ["gGRRGg"], bx + 5, by - 3, pal)
		# Crossbow held forward in 3/4 stance
		_paint(im, CROSSBOW, bx + 12 + int(pose == "strike"), by + 11, pal)
	elif kind == "medic":
		var mx = 15 + lean
		var my = 10 + crouch
		_paint(im, legs.slice(2), mx, my + 24, pal)
		_paint(im, TORSO_ROBE, mx, my + 10, pal)
		_paint(im, HEAD_STRATEGIST, mx, my, pal)
		if tier >= 2:
			_paint(im, [" gGGg "], mx + 5, my - 1, pal)
		if tier >= 3:
			_paint(im, ["gGMMGg"], mx + 5, my - 2, pal)
		# Classic strategist white feather fan raised in front
		_paint(im, FEATHER_FAN, mx + 12, my + 11 - int(pose == "cast") * 2, pal)
	else:
		# Classic JoJo-den infantry/swordsman: 3/4 stance, raised curved sabre, round shield
		var ix = 15 + lean
		var iy = 10 + crouch
		_paint(im, legs, ix, iy + 21, pal)
		_paint(im, TORSO_ARMOR, ix, iy + 10, pal)
		_paint(im, HEAD_INFANTRY, ix, iy, pal)
		if tier >= 2:
			_paint(im, [" rRRr ", " gGGg "], ix + 5, iy - 2, pal)
		if tier >= 3:
			_paint(im, ["gGRRGg"], ix + 5, iy - 3, pal)
			_paint(im, ["rR", "rR", "rR", "rR", "rr"], ix - 1, iy + 11, pal)
		if pose == "strike":
			_paint(im, SABRE_SLASH, ix + 12, iy + 11, pal)
		else:
			_paint(im, SABRE_UP, ix + 12, iy + 6, pal)
		_paint(im, SHIELD_ROUND, ix - 3, iy + 13, pal)

	_outline(im, Color("140f0c"))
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
				col = Color("1d340d").lerp(Color("3e6018"), v)
				if fine < 0.22:
					col = col.darkened(0.22)
			elif symbol in ["r", "s"]:
				col = Color("7c6e53").lerp(Color("a39574"), v)
				if fine > 0.88:
					col = Color("b5a785")
				elif fine < 0.14:
					col = Color("665a43")
			elif symbol == "p":
				col = Color("6b6928").lerp(Color("9c933c"), v)
				if (x + y * 2) % 5 == 0 and fine > 0.55:
					col = Color("b8aa4d")
			else:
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
