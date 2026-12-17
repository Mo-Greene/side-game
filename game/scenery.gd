extends RefCounted

# Pixel scenery is authored at 48 pixels per cell. Objects have 12 pixels of
# headroom so foliage, mountains and roof ridges can overlap the row above.
const W = 48
const H = 60
const LEAVES = ["1e453d","2d6147","48804b","76a256","afbe60"]
const PINE = ["16393a","215047","2d694e","53915d","88ae65"]
var im
var rng = RandomNumberGenerator.new()

func _rect(x,y,w,h,color):
	var bounds = Rect2i(int(x),int(y),int(w),int(h)).intersection(Rect2i(0,0,W,H))
	if bounds.has_area():
		im.fill_rect(bounds,Color(color))

func _dot(x,y,color):
	if x>=0 and y>=0 and x<W and y<H:
		im.set_pixel(x,y,Color(color))

func _ellipse(x,y,w,h,color):
	for k in range(-h,h+1):
		var dx = roundi(w*sqrt(maxf(0,1.0-k*k/float(h*h))))
		_rect(x-dx,y+k,2*dx+1,1,color)

func _pine(x,y,h):
	_ellipse(x+2,y+1,7,2,"132e327d")
	_rect(x-1,y-9,3,10,"302e2b")
	_rect(x-1,y-8,1,8,"99603a")
	for i in 4:
		var bottom = y-4-i*(h-7)/5.0
		var width = 9-i*2
		for j in range(int(h*0.44)):
			var spread = maxi(0,roundi(width*(1.0-j/(h*0.44))))
			var left = x-spread
			var right = x+spread
			var row = int(bottom)-j
			_rect(left,row,2*spread+1,1,PINE[0])
			if j>1:
				_rect(left+1,row,spread,1,PINE[2])
				_rect(x,row,spread,1,PINE[1])
				_rect(left,row,1+rng.randi_range(0,1),1,PINE[3])
				if j%3==0:
					_dot(left+1,row,PINE[4])
					_dot(right,row,PINE[2])
			if j==0:
				for a in range(left,right,3):
					_dot(a,row+1,PINE[0])

func _oak(x,y):
	_ellipse(x+2,y,10,3,"173c3388")
	_rect(x-1,y-9,3,10,"3f3024")
	_rect(x-1,y-7,1,7,"b47649")
	for part in [Vector2i(0,-11),Vector2i(-6,-11),Vector2i(5,-13),Vector2i(-1,-17)]:
		var a = x+part.x
		var b = y+part.y
		_ellipse(a,b,6,5,LEAVES[0])
		_ellipse(a-1,b-1,5,4,LEAVES[1])
		_ellipse(a-2,b-3,4,2,LEAVES[2])
		for i in 8:
			var k = rng.randi_range(-4,3)
			_rect(a+k-1,b-rng.randi_range(2,5),rng.randi_range(1,3),1,LEAVES[rng.randi_range(2,4)])

func _peak(x,y,h):
	_ellipse(x,y-1,17,3,"203b3377")
	for i in h:
		var w = 1+int(pow(i/float(h),1.48)*20)
		var mid = x+roundi(1.4*sin(i*0.28)-i*0.11)
		var row = y-h+i
		_rect(mid-w,row,w*2+2,1,"374148")
		_rect(mid-w+1,row,w+1,1,"90866d")
		_rect(mid,row,w,1,"53595a")
		_rect(mid-w+1,row,1+int(w*0.27),1,"b9ac85")
		_rect(mid+int(w*0.6),row,1+int(w*0.22),1,"464950")
		if i<h*0.32:
			_rect(mid-w+1,row,1+w,1,"e3d5ae")
		for j in range(w/4.0):
			_dot(mid+rng.randi_range(-w,w),row,"746f60" if i%3 else "b7a47e")

func _meadow(marsh):
	if not marsh:
		for j in 24:
			var x = rng.randi_range(3,44)
			var y = rng.randi_range(16,57)
			var len_ = rng.randi_range(2,6)
			_rect(x,y,len_,1,"698a48" if j%3 else "d5c965")
			_rect(x-1,y-1,len_-1,1,"b3c963" if j%4 else "9eb45b")
	for j in (7 if marsh else 5):
		var x = rng.randi_range(6,42)
		var y = rng.randi_range(15,56)
		if marsh:
			_ellipse(x,y,8,3,"57795e")
			_ellipse(x,y,7,2,"598f83")
			_rect(x-5,y-1,6,1,"aad3a2")
		for i in 5:
			var a = x+rng.randi_range(-6,6)
			var b = y+rng.randi_range(-2,2)
			var h = rng.randi_range(2,6 if marsh else 4)
			_rect(a,b-h,1,h,"526d39")
			_dot(a-1,b-h,"c5ce6d")
			_dot(a+1,b-h+1,"7f9c44")
			if marsh or rng.randf()<0.34:
				_rect(a,b-h-2,1,2,"b2823b" if marsh else "ffdb81")

func _flag(x,y):
	_rect(x,y,2,17,"42342d")
	_rect(x,y-2,2,2,"f8ce6c")
	for i in 11:
		var a = y+1+int(1.1*sin(i*0.57))
		_rect(x+2+i,a,1,8-i%3,"742c2d")
		_rect(x+2+i,a,1,6-i%3,"cf4827")
		_dot(x+2+i,a,"ffba50")

func _bricks(x,y,w,h):
	_rect(x-1,y-1,w+2,h+2,"373d3e")
	for row in range(0,h,4):
		var start = -4 if row%8 else 0
		for col in range(start,w,9):
			var b = maxi(0,col)
			var span = maxi(1,mini(col+8,w)-b)
			_rect(x+b,y+row,span,mini(3,h-row),["747473","8a8780","858176","797974"][rng.randi_range(0,3)])
			_rect(x+b,y+row,span,1,"aaa390")

func _wall(links):
	var x0 = 0 if links&8 else 9
	var x1 = 48 if links&2 else 39
	if links&5:
		var y0 = 12 if links&1 else 21
		var y1 = 60 if links&4 else 53
		_rect(7,y0,38,y1-y0,"342e2973")
		_bricks(8,y0,32,y1-y0)
		_rect(14,y0,20,y1-y0,"504e49")
		for y in range(y0,y1,4):
			var cut = rng.randi_range(18,29)
			_rect(15,y,cut-15,3,"928b7a" if y%8 else "9f937a")
			_rect(cut+1,y,32-cut,3,"807d71" if y%8 else "928a78")
			_rect(15,y,cut-15,1,"b4a98c")
			_rect(cut+1,y,32-cut,1,"aaa288")
		for y in range(y0,y1,8):
			for x in [9,33]:
				_rect(x-1,y,8,7,"3e4141")
				_rect(x,y,6,5,"90897e")
				_rect(x,y,6,2,"d6c5a0")
				_rect(x,y,1,5,"b3ad9a")
		if links==5:
			_rect(9,27,5,12,"412c29")
			_rect(10,26,3,10,"aa3f2a")
			_rect(10,26,3,2,"dfb75e")
	if links&10 or not links&5:
		_rect(x0,26,x1-x0,29,"302d286b")
		_bricks(x0,26,x1-x0,24)
		_rect(x0,22,x1-x0,11,"454948")
		_rect(x0,22,x1-x0,2,"d2c3a5")
		_rect(x0,24,x1-x0,6,"998f78")
		_rect(x0,30,x1-x0,2,"c3b59b")
		for x in range(x0,x1,8):
			_rect(x,17,6,6,"55585a")
			_rect(x,16,6,3,"d3c7ad")
			_rect(x,20,6,2,"8f8b7e")
			_rect(x,27,6,5,"626565")
			_rect(x,26,6,2,"cfbf9d")
	if links!=5 and links!=10:
		_bricks(9,26,30,26)
		_roof(24,25,20,false)
		_flag(20,4)

func _roof(x,y,w,straw):
	var main = "be7842" if straw else "3e5359"
	var lit = "f3b85e" if straw else "66808a"
	_rect(x-w+1,y-1,w*2,4,"382f2c")
	for j in 11:
		var dx = w-j
		_rect(x-dx,y-j,dx*2,1,main)
		for i in range(-dx,dx,4):
			_dot(x+i,y-j,lit)
	_rect(x-w,y-2,w*2,2,lit)
	_rect(x-w+9,y-12,2*w-18,2,"283538")
	_rect(x-w+8,y-13,2*w-16,1,"d8ac61")
	for edge in [-1,1]:
		_rect(x+edge*w-2,y-5,4,5,"2e3b40")
		_rect(x+edge*w-2,y-6,4,2,"c7a664")
		_rect(x+edge*(w-9)-1,y-15,3,3,"e9bd66")

func _building(kind):
	var gate = kind=="G"
	var warehouse = kind=="store"
	_ellipse(25,51,21,5,"27301c82")
	_bricks(6,34,36,17)
	_rect(9,21,30,15,"593533")
	for i in 5:
		_rect(10+i*6,23,4,9,"edbe6e" if warehouse else "d99658")
		_rect(12+i*6,23,1,10,"773e2b")
	_rect(8,32,32,3,"aa472b")
	_rect(7,34,34,1,"e7a348")
	_roof(24,24,21,warehouse)
	if gate:
		for side in [3,40]:
			_rect(side,22,5,32,"5c3025")
			_rect(side+1,22,2,32,"bc4432")
			_rect(side-1,19,7,5,"e2ad53")
			_rect(side+1,10,2,10,"77412c")
			_rect(side-1,10,6,6,"d84426")
		_roof(24,17,22,false)
		_rect(16,39,16,14,"272628")
		_rect(18,37,12,16,"272628")
		_rect(20,44,8,10,"90724f")
		_rect(19,51,10,4,"bc9563")
		for i in [11,36]:
			_rect(i,31,2,17,"73292a")
			_rect(i-1,33,4,5,"e9562e")
			_rect(i-1,37,4,1,"efb349")
	elif warehouse:
		_rect(17,35,14,17,"533a2d")
		_rect(18,36,12,15,"be7d3c")
		_rect(23,36,2,15,"56362b")
	else:
		_flag(20,4)
		_rect(18,37,12,13,"3f3432")
		_rect(19,37,10,12,"7e392b")
		_rect(23,37,2,12,"c68740")

func sprite(kind,variant):
	im = Image.create(W,H,false,Image.FORMAT_RGBA8)
	rng.seed = 9001+variant*127
	match kind:
		"T":
			_ellipse(24,37,23,19,"4065346a")
			for off in [Vector2i(12,33),Vector2i(30,30),Vector2i(20,43),Vector2i(38,45),Vector2i(8,50),Vector2i(27,55)]:
				var x = off.x+rng.randi_range(-2,2)
				if rng.randf()<0.47:
					_oak(x,off.y)
				else:
					_pine(x,off.y,rng.randi_range(21,29))
		"^":
			_peak(29,48,42)
			_peak(13,51,29)
			_pine(37,54,17)
			_pine(8,56,14)
		"m","g":
			_meadow(kind=="m")
		"#":
			_wall(variant)
		"C","G","store":
			_building(kind)
		"ruin":
			_ellipse(24,37,20,14,"4d4138")
			for i in 45:
				_rect(rng.randi_range(6,38),rng.randi_range(27,46),6,3,["675147","282727","995b39"][i%3])
	return ImageTexture.create_from_image(im)

# A water cell is made of connected channels around a central pool. The shore
# curves through bends and forks instead of tracing four square tile edges.
func water(links,ford):
	im = Image.create(W,W,false,Image.FORMAT_RGBA8)
	rng.seed = 454+links
	for y in W:
		for x in W:
			var dx = x-23.5
			var dy = y-23.5
			var width = 17.3+1.1*sin(x*0.34+y*0.17)+rng.randf_range(-1.1,1.1)
			var d = sqrt(dx*dx+dy*dy)
			if (dy<0 and links&1) or (dy>0 and links&4):
				d = minf(d,absf(dx))
			if (dx>0 and links&2) or (dx<0 and links&8):
				d = minf(d,absf(dy))
			var edge = width-d
			var color = Color("a4af73")
			if edge>=0:
				color = Color("69aaa0").lerp(Color("347583"),clampf(edge*0.075,0,1))
				if edge<1.4:
					color=Color("a6d7b6")
			elif edge>-1.8:
				color=Color("dccc8b")
			elif edge>-3.2:
				color=Color("988754")
			var band = sin(y*2.3+floorf(x*0.16)*1.3)
			im.set_pixel(x,y,color.lightened((band+1)*0.036))
	for i in 14:
		var a = rng.randi_range(10,31)
		var b = rng.randi_range(2,45)
		if im.get_pixel(a,b).b>0.5:
			_rect(a,b,rng.randi_range(3,7),1,"91cbb8")
	if ford:
		for i in 8:
			var x = 4+5*i
			var y = 22+rng.randi_range(-4,4)
			_ellipse(x,y+1,3,2,"345c54")
			_ellipse(x-1,y,3,2,"b3a780")
			_rect(x-2,y-1,3,1,"e5d6ad")
	return ImageTexture.create_from_image(im)
