extends RefCounted

# Hand-drawn pixel layers. Each row uses a shared outline and a faction palette.
const BODY = [
"      kk           ",
"     krrk          ",
"     krkk          ",
"    kggggkk        ",
"   kclllccck       ",
"   kcccccgsck      ",
"  kccggggggggk     ",
"  kskhhfhhffk      ",
"  kskhfkkffkk      ",
"  kskhfkkffkk      ",
"   kkshffffhk      ",
"  kcgkkhhkkk       ",
" kcllcgggccsk      ",
" kccckcscsksk      ",
" kgggkhccckfk      ",
" kffhkgwwggkk      ",
"  kkcccsccsk       ",
"  kccscccscsk      ",
"  kgggggggggk      ",
"   kwwk  kwwk      ",
"   kkkk  kkkkk     "]
const HORSE = [
"              k  k   ",
"             kwkkwk  ",
"           kkkbwwbk  ",
"          kwbbbbbfbk ",
"        kkkwbkbwkbbk ",
"  kkkkkkggkwbbgggbbk ",
" kwbbbggrrgwbbbkghhk ",
"kkbbbggrrrggbbbk kk  ",
"kwwbbbggrrgbbbk      ",
"kwkbbbwgggwbbbk      ",
"k kbbwwwwwwbkbbk     ",
"  kbwk   kbwk kbk    ",
"  kwk    kwk  kkk    ",
" kkk    kkk          "]
const CART = [
"      kkkk         ",
"    kkggggkk       ",
"   kgfgfggggk      ",
"  kgfgfggghghk     ",
"  kgfgfggghghk     ",
" kbbbbbbbbbbbbk    ",
" kgghhggghhgggk    ",
" kbwwwwwwwwwwbk    ",
" kgbkkkgggkkkggkkk ",
" kkkghgkkkghgkkkkk ",
"  khwbgkkhwbgk     ",
"  kgbghkkgbghk     ",
"   kkkk  kkkk      "]
const TREE = [
"      a      ",
"     aba     ",
"    abca     ",
"   abccca    ",
"  abcaccda   ",
"    abcda    ",
"   abcccda   ",
"  abccaccda  ",
" abccddccdda ",
"   abccdda   ",
"  abccccdda  ",
" abccddccdda ",
"abccdddcdddda",
"  addddddda  ",
"     kwk     ",
"     kwk     "]

static func _paint(im, rows, x, y, pal):
	for j in rows.size():
		for i in rows[j].length():
			var key = rows[j][i]
			if key != " ":
				im.set_pixel(x+i,y+j,Color(pal[key]))

const POSES = ["idle","stride","push","ready","strike","hurt","cast"]
const RUN = [
	["  kwwk   kwwk      ","  kkkk    kkkk     "],
	["    kwk kwwk       ","    kkk kkkk       "]]
const GALLOP = [
	[" kbwk     kbwk  kbk  ","kwk       kwk    kwk ","kkk      kkk     kkk "],
	["   kwk   kbwk kbk    ","    kwk  kwk kwk     ","    kkk  kkk kkk     "]]

static func _body(im,pal,y,pose):
	var lean = {"ready":-1,"hurt":-2,"strike":2,"cast":1}.get(pose,0)
	var crouch = int(pose in ["ready","hurt","push"])
	var head = BODY.slice(0,11)
	if pose=="hurt":
		head[8] = "  kskhfhkffhk      "
		head[9] = "  kskhfkffkkk      "
	_paint(im,head,5+lean,y+crouch,pal)
	_paint(im,BODY.slice(11,19),5+signi(lean),y+11+crouch,pal)
	var feet = BODY.slice(19)
	if pose in ["stride","strike","ready"]:
		feet = RUN[0]
	elif pose=="push":
		feet = RUN[1]
	_paint(im,feet,5,y+19+crouch,pal)

static func unit(kind, enemy, pose="idle"):
	var im = Image.create(32,32,false,Image.FORMAT_RGBA8)
	var pal = {"k":"201f24","b":"ad6645","w":"603c35","f":"ffdaa0","h":"d99863","g":"f7c568","s":"526074","r":"ec5136","c":"3276a4","l":"8bddec"}
	if enemy:
		pal.merge({"c":"ba4130","l":"ff9060","r":"f7b043"},true)
	if kind == "medic":
		pal.merge({"c":"eae5c9","l":"ffffff","g":"64cfad","s":"419782"},true)
	var armed = pose not in ["ready","strike","cast"]
	if kind == "cart":
		var wagon = CART.duplicate()
		if pose in ["stride","push"]:
			wagon[9] = " kkkgwgkkkgwgkkkkk "
			wagon[10] = "  khghgkkhghgk     "
			wagon[11] = "  kgwgkkkgwgkk     "
		_paint(im,wagon,6,12+int(pose=="push"),pal)
	elif kind == "horse":
		_body(im,pal,1,pose)
		_paint(im,HORSE.slice(0,11),5,13,pal)
		var legs = HORSE.slice(11)
		if pose in ["stride","strike"]:
			legs = GALLOP[0]
		elif pose in ["push","ready"]:
			legs = GALLOP[1]
		_paint(im,legs,5,24,pal)
		if armed:
			_paint(im,["  k  "," kgk ","kgggk"," kkk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "],21,1,pal)
	else:
		_body(im,pal,5,pose)
		if kind == "bow":
			if armed:
				_paint(im,["kgk    ","kwgk   ","k kgk  ","k  kgk ","k   kgk","k   kwk","k   kwk","hwwwwgg","k   kwk","k   kwk","k  kgk ","k kgk  ","kwgk   ","kgk    "],19,10,pal)
			_paint(im,["krrk "," kwkk","  kwk"],6,5,pal)
		elif kind == "medic":
			if armed:
				_paint(im,["  kkk "," kglgk"," kgkgk","  kgk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk ","  kwk "],19,9,pal)
		else:
			if armed:
				_paint(im,["  k  "," kfk "," kfgk","kffgk","kgggk"," kkk ","krrrk","krkk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "," kwk "],19,3,pal)
			_paint(im,[" kgggk ","kgllcgk","kgcccgk","kgcgcgk"," kgcgk ","  kgk  "],6 if pose=="ready" else 5,17,pal)
	return ImageTexture.create_from_image(im)

static func tile(symbol, seed_value):
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value + 137
	var im = Image.create(40,40,false,Image.FORMAT_RGBA8)
	var river = symbol in ["~","w","="]
	var base = Color("448b93") if river else Color("a3ad72").lerp(Color("8fa563"),rng.randf()*0.7)
	if symbol == "T":
		base = Color("758e58")
	im.fill(base)
	for i in 65:
		var x = rng.randi_range(1,37)
		var y = rng.randi_range(0,39)
		var color = base.lightened(rng.randf()*0.16) if i%2 else base.darkened(rng.randf()*0.10)
		im.fill_rect(Rect2i(x,y,mini(40-x,rng.randi_range(2,9) if river else 2),1),color)
		if not river and i%7 == 0 and y>1:
			im.set_pixel(x,y-1,base.darkened(0.17))
			im.set_pixel(x+1,y-2,base.darkened(0.13))
	if river:
		for i in 7:
			var x = rng.randi_range(0,31)
			var y = rng.randi_range(1,39)
			im.fill_rect(Rect2i(x,y,6,1),Color("82c3bf"))
			im.fill_rect(Rect2i(x+6,y-1,2,1),Color("82c3bf"))
	match symbol:
		"r":
			for x in 40:
				var offset = rng.randi_range(-2,2)
				for y in range(6+offset,34+offset):
					var tone = Color("cbb37a") if y not in [12,13,26,27] else Color("b19863")
					im.set_pixel(x,y,tone.darkened(rng.randf()*0.058))
			for i in 16:
				im.fill_rect(Rect2i(rng.randi_range(0,37),rng.randi_range(7,33),3,1),Color("dfc38a"))
		"p":
			for y in range(4,39,5):
				for x in range(1,37,5):
					var n = rng.randi_range(0,1)
					im.fill_rect(Rect2i(x+n,y-2,2,4),Color("8e8447"))
					im.set_pixel(x+n,y-3,Color("ecd380"))
					im.set_pixel(x+n+1,y-2,Color("d7b864"))
					im.set_pixel(x+n+2,y-1,Color("dac46c"))
		"T":
			var pal = {"a":"355442","b":"91ae57","c":"52804c","d":"385e42","k":"384133","w":"81583c"}
			for v in [Vector2i(4,3),Vector2i(20,1),Vector2i(1,17),Vector2i(22,17),Vector2i(12,20)]:
				_paint(im,TREE,v.x,v.y,pal)
		"w":
			for i in 13:
				var x = rng.randi_range(0,34)
				var y = rng.randi_range(7,32)
				im.fill_rect(Rect2i(x,y,6,3),Color("2d6266"))
				im.fill_rect(Rect2i(x+1,y-1,4,3),Color("bfba92"))
		"=":
			im.fill_rect(Rect2i(0,5,40,32),Color("584238"))
			for x in range(0,40,5):
				im.fill_rect(Rect2i(x,6,4,26),Color("cb945b"))
				im.fill_rect(Rect2i(x,6,1,26),Color("ebba7a"))
			for y in [6,31]:
				im.fill_rect(Rect2i(0,y,40,2),Color("98613e"))
				for x in [1,34]:
					im.fill_rect(Rect2i(x,y-3,5,6),Color("694031"))
					im.fill_rect(Rect2i(x,y-3,5,2),Color("f0b865"))
	return ImageTexture.create_from_image(im)
