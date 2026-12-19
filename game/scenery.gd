extends RefCounted

# Classic 16-bit Koei Sangokushi top-down architectural & natural scenery (48x60).
const W = 48
const H = 60
const WOODS = ["162b0b", "233e10", "355717", "4c701e", "648727"]
const ROOF_BLUE = ["1a364d", "274e6e", "3c6f94", "6296b8"]
var im
var rng = RandomNumberGenerator.new()

func _rect(x, y, w, h, color):
	var bounds = Rect2i(int(x), int(y), int(w), int(h)).intersection(Rect2i(0, 0, W, H))
	if bounds.has_area():
		im.fill_rect(bounds, Color(color))

func _dot(x, y, color):
	if x >= 0 and y >= 0 and x < W and y < H:
		im.set_pixel(x, y, Color(color))

func _ellipse(x, y, w, h, color):
	for k in range(-h, h + 1):
		var dx = roundi(w * sqrt(maxf(0.0, 1.0 - k * k / float(maxi(1, h * h)))))
		_rect(x - dx, y + k, 2 * dx + 1, 1, color)

# Organic clustered dark forest canopy matching classic JoJo-den woods
func _canopy(cx: int, cy: int, rad: int):
	_ellipse(cx + 2, cy + 3, rad, int(rad * 0.65), "0e1c0788")
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			var d = sqrt(float(dx * dx + dy * dy)) / float(rad)
			var jitter = rng.randf_range(-0.22, 0.22)
			if d + jitter > 1.0:
				continue
			var shade = clampf(0.55 - (dx * 0.28 + dy * 0.42) / float(rad) + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
			var idx = clampi(int(shade * 4.9), 0, 4)
			_dot(cx + dx, cy + dy, WOODS[idx])

func _mountain():
	# Rocky rugged Koei hillside with mossy flanks & granite ridges
	for i in 44:
		var t = float(i) / 44.0
		var half_w = 3 + int(pow(t, 1.25) * 21.0)
		var cx = 24 + roundi(sin(i * 0.22) * 2.0)
		var row = 14 + i
		for dx in range(-half_w, half_w + 1):
			var side = float(dx) / float(maxi(1, half_w))
			var n = rng.randf()
			var col = "3c352b"
			if side < -0.25:
				col = "8c826a" if n > 0.45 else "706753"
			elif side < 0.2:
				col = "6b624f" if n > 0.5 else "574f3f"
			else:
				col = "474033" if n > 0.4 else "322c23"
			if t > 0.62 and n > 0.58:
				col = WOODS[1] if side > 0 else WOODS[2]
			_dot(cx + dx, row, col)
	# Secondary shoulder peak
	for i in 26:
		var t = float(i) / 26.0
		var half_w = 2 + int(pow(t, 1.2) * 12.0)
		var cx = 12
		var row = 30 + i
		for dx in range(-half_w, half_w + 1):
			var col = "786e58" if dx < 0 else "4a4335"
			if rng.randf() < 0.35:
				col = "5c5443"
			_dot(cx + dx, row, col)

func _meadow(marsh):
	if marsh:
		for j in 6:
			var x = rng.randi_range(8, 38)
			var y = rng.randi_range(18, 54)
			_ellipse(x, y, 7, 3, "2a4236")
			_ellipse(x, y, 5, 2, "375a54")
			_rect(x - 3, y - 1, 4, 1, "6a8f7c")
	else:
		# Subtle dark grass tufts matching Koei steppe/plain
		for j in 26:
			var x = rng.randi_range(3, 44)
			var y = rng.randi_range(15, 57)
			_dot(x, y, "324d11")
			_dot(x + 1, y - 1, "5c7d21")
			if j % 3 == 0:
				_dot(x - 1, y - 1, "476618")

# Heavy stone masonry bricks matching the reference fortress wall
func _masonry(x, y, w, h):
	_rect(x, y, w, h, "383126")
	for row in range(0, h, 4):
		var offset = -3 if (row % 8 != 0) else 0
		for col in range(offset, w, 7):
			var bx = maxi(0, col)
			var bw = maxi(1, mini(col + 6, w) - bx)
			var bh = mini(3, h - row)
			var stone = ["6b604c", "7a6e58", "615745", "736852"][rng.randi_range(0, 3)]
			_rect(x + bx, y + row, bw, bh, stone)
			_rect(x + bx, y + row, bw, 1, "8c7f67")

# Classic JoJo-den wide stone wall with bright pale-stone top walkway & thick masonry facade
func _wall(links):
	var x0 = 0 if (links & 8) else 6
	var x1 = 48 if (links & 2) else 42
	# Ground drop shadow
	_rect(x0, 52, x1 - x0, 6, "12100b88")
	if links & 5:
		var y0 = 12 if (links & 1) else 18
		var y1 = 60 if (links & 4) else 54
		_masonry(8, y0, 32, y1 - y0)
		# Pale stone top rampart walkway (exact tone from reference screenshot)
		_rect(13, y0, 22, y1 - y0, "cfc6a3")
		for py in range(y0, y1, 3):
			_rect(14, py, 20, 1, "ded6b6" if (py % 6 == 0) else "bfb592")
		# Left & right crenellated stone parapets
		for py in range(y0, y1, 6):
			_rect(9, py, 4, 4, "6b604b")
			_rect(9, py, 4, 2, "a89e80")
			_rect(35, py, 4, 4, "6b604b")
			_rect(35, py, 4, 2, "a89e80")
	if (links & 10) or not (links & 5):
		_masonry(x0, 30, x1 - x0, 24)
		# Bright pale stone walkway on top of wall
		_rect(x0, 18, x1 - x0, 12, "cfc6a3")
		for px in range(x0, x1, 4):
			_rect(px, 19, 3, 10, "dcd4b4" if (px % 8 == 0) else "c4ba97")
		# Top & front stone battlements
		_rect(x0, 14, x1 - x0, 4, "5e5442")
		_rect(x0, 29, x1 - x0, 3, "4a4133")
		for px in range(x0, x1, 6):
			_rect(px, 13, 4, 4, "9e9478")
			_rect(px, 13, 4, 1, "e3dcc0")
			_rect(px, 28, 4, 3, "8c8268")

# Koei-style blue-grey tiled barracks/hall roof (exact match to reference fortress interior buildings)
func _blue_roof(x, y, w, h):
	_rect(x - 1, y + h, w + 2, 3, "14110c88")
	_rect(x, y, w, h, ROOF_BLUE[0])
	_rect(x + 1, y + 1, w - 2, h - 2, ROOF_BLUE[1])
	for rx in range(x + 2, x + w - 2, 3):
		_rect(rx, y + 1, 1, h - 2, ROOF_BLUE[2])
	# Ridge beam across center
	@warning_ignore("integer_division")
	var mid = y + h / 2
	_rect(x, mid - 1, w, 2, ROOF_BLUE[3])
	_rect(x + 1, mid, w - 2, 1, "98bdd4")

func _building(kind):
	if kind == "B":
		# Barracks (병영): packed earth yard + twin classic blue-tiled Koei military halls
		_rect(4, 16, 40, 40, "8a7b5e")
		_rect(5, 17, 38, 38, "9c8d6d")
		_blue_roof(7, 19, 34, 13)
		_rect(9, 32, 30, 4, "594b3a")
		_rect(21, 32, 6, 4, "241d16")
		_blue_roof(7, 39, 15, 12)
		_blue_roof(26, 39, 15, 12)
		_rect(8, 51, 13, 3, "594b3a")
		_rect(27, 51, 13, 3, "594b3a")
		return
	if kind == "G":
		# Gatehouse (성문): heavy stone arch + blue-tiled gate tower
		_rect(4, 52, 40, 5, "12100b88")
		_masonry(4, 24, 40, 29)
		_rect(15, 36, 18, 17, "1f1a16")
		_rect(17, 34, 14, 19, "1f1a16")
		_rect(19, 41, 10, 12, "786346")
		_blue_roof(6, 14, 36, 14)
		return
	if kind == "store":
		# Granary / Supply depot
		_rect(5, 50, 38, 5, "12100b88")
		_masonry(7, 34, 34, 17)
		_rect(10, 24, 28, 12, "8a6d45")
		_rect(18, 37, 12, 14, "473524")
		_rect(6, 16, 36, 10, "a67c42")
		_rect(8, 18, 32, 6, "c49a58")
		return
	# Fort / Keep (보루): thick stone bastion + commanding blue-tiled hall
	_rect(4, 51, 40, 6, "12100b88")
	_masonry(5, 28, 38, 25)
	_rect(18, 39, 12, 14, "2b221b")
	_rect(20, 40, 8, 13, "6b482e")
	_blue_roof(8, 15, 32, 15)

func sprite(kind, variant):
	im = Image.create(W, H, false, Image.FORMAT_RGBA8)
	rng.seed = 9001 + variant * 127
	match kind:
		"T":
			for off in [Vector2i(13, 28), Vector2i(33, 26), Vector2i(22, 38), Vector2i(36, 44), Vector2i(11, 46), Vector2i(25, 51)]:
				_canopy(off.x + rng.randi_range(-2, 2), off.y + rng.randi_range(-2, 2), rng.randi_range(8, 11))
		"^":
			_mountain()
		"m", "g":
			_meadow(kind == "m")
		"#":
			_wall(variant)
		"C", "G", "B", "store":
			_building(kind)
		"ruin":
			_ellipse(24, 38, 20, 12, "3d332a")
			for i in 40:
				_rect(rng.randi_range(6, 38), rng.randi_range(26, 48), 5, 3, ["594a3d", "2b2520", "7a6852"][i % 3])
	return ImageTexture.create_from_image(im)

func water(links, ford):
	im = Image.create(W, W, false, Image.FORMAT_RGBA8)
	rng.seed = 454 + links
	for y in W:
		for x in W:
			var dx = x - 23.5
			var dy = y - 23.5
			var width = 18.0 + 1.0 * sin(x * 0.3 + y * 0.2) + rng.randf_range(-1.0, 1.0)
			var d = sqrt(dx * dx + dy * dy)
			if (dy < 0 and links & 1) or (dy > 0 and links & 4):
				d = minf(d, absf(dx))
			if (dx > 0 and links & 2) or (dx < 0 and links & 8):
				d = minf(d, absf(dy))
			var edge = width - d
			var color = Color("4b6b1e").darkened(rng.randf() * 0.14)
			if edge >= 0:
				color = Color("326582").lerp(Color("1c425c"), clampf(edge * 0.08, 0.0, 1.0))
				if edge < 1.3:
					color = Color("5e8796")
			elif edge > -2.2:
				color = Color("8a7c5e").darkened(rng.randf() * 0.12)
			elif edge > -3.8:
				color = Color("6b6340")
			im.set_pixel(x, y, color)
	for i in 12:
		var a = rng.randi_range(10, 31)
		var b = rng.randi_range(2, 44)
		if im.get_pixel(a, b).b > 0.42:
			_rect(a, b, rng.randi_range(3, 6), 1, "699cb3")
	if ford:
		for i in 9:
			var x = 4 + 4 * i
			var y = 22 + rng.randi_range(-4, 4)
			_ellipse(x, y + 1, 3, 2, "27444d")
			_ellipse(x - 1, y, 3, 2, "968968")
			_rect(x - 2, y - 1, 2, 1, "bfb38e")
	return ImageTexture.create_from_image(im)
