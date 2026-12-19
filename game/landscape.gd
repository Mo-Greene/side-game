extends Node2D

const Scenery = preload("res://game/scenery.gd")
const Pack = preload("res://game/pack.gd")
const Field = preload("res://game/field.gd")
const NORTH = Vector2i.UP
const EAST = Vector2i.RIGHT
const SOUTH = Vector2i.DOWN
const WEST = Vector2i.LEFT
const DIRS = [NORTH,EAST,SOUTH,WEST]
const WATER = ["w","~","="]
const ROADS = ["r","s","=","G"]
const SHADE = [Color("ece8dc"),Color("e2dccb"),Color("d4cbb6"),Color("c7bca6"),Color("bdb39e")]

var painter = Scenery.new()
var props = {}
var draws = 0
var embedded = false
var p
var origin
var cell
var rise
var tiles
var face

func configure(data,top_left,step,textures,font):
	p = data
	origin = top_left
	cell = step
	rise = Field.RISE*cell
	tiles = textures
	face = font
	queue_redraw()

func scenery(key,variant=0):
	var token = key+str(variant)
	if token not in props:
		props[token]=painter.sprite(key,variant)
	return props[token]

func _key(v):
	return p.battle.map[v.y][v.x] if p.inside(v) else Field.VOID

func _tile(v):
	return Rect2(origin+p.field.top(v)*cell,Vector2.ONE*cell)

func _backdrop():
	draw_rect(Rect2(0,0,1440,900),Color("15100d"))
	# Faint parchment map contour lines outside the playable battlefield.
	for ring in 17:
		var poly = PackedVector2Array()
		for i in 121:
			var a = TAU*i/120
			var r = 0.59+ring*0.054+0.042*sin(5*a+ring*0.31)+0.033*sin(8*a-ring*0.08)+0.022*sin(17*a)
			var pos = Vector2(528,483)+Vector2(437*cos(a),327*sin(a))*r
			if pos.x>9 and pos.x<1028 and pos.y>94 and pos.y<841:
				poly.append(pos)
			else:
				if poly.size()>1:
					draw_polyline(poly,Color("c8a36314"),1)
				poly.clear()
		if poly.size()>1:
			draw_polyline(poly,Color("c8a36314"),1)

func _cliff(v,tile,key):
	var south = v+SOUTH
	var outside = not p.inside(south)
	if outside and v in p.field.outlines:
		return
	var drop = (p.field.height(v)-p.field.height(south))*rise
	var wh = tile.size.x
	if outside:
		drop += 0.16*wh
	if drop<=0:
		return
	var y = tile.end.y-1
	var wet = key in WATER
	var base = Color("225362" if wet else ("53443d" if drop>rise*1.4 else "725d46"))
	draw_rect(Rect2(tile.position.x,y,wh+0.5,drop+1),base)
	for k in 12:
		var x = tile.position.x+k*wh/12.0
		var n = (v.x*79+v.y*71+k*17+k*k*11)%13
		var height = drop*(0.38+0.041*n)
		var shade = Color("387987" if wet else "946d4a").lightened(n*0.014)
		draw_rect(Rect2(x,y,wh/12.0+0.4,height),shade)
		if n%3==0:
			draw_rect(Rect2(x,y,wh/33,drop*0.92),Color("172e397d"))
		draw_rect(Rect2(x,y,wh/12.0+0.4,wh*0.035+wh*0.008*(n%4)),Color("67aea5" if wet else "575133"))
	if not outside and drop>rise*1.4:
		draw_line(Vector2(tile.position.x,y+drop-2),Vector2(tile.end.x,y+drop-2),Color("342e2b"),2)

func _rim(v,tile,key):
	var matrix = Transform2D(0.0,Vector2.ONE*cell,0.0,tile.position)
	var depth = Vector2.DOWN*(p.field.height(v)*rise+cell*0.14)
	var wet = key in WATER
	for edge in p.field.outlines[v].edges:
		var points = matrix*edge[1]
		draw_polyline(points,Color("081314"),cell*0.09)
		if edge[0]==0:
			continue
		for i in range(1,points.size()):
			var a = points[i-1]
			var b = points[i]
			if a.x<b.x or absf(a.x-b.x)<0.01:
				continue
			var n = (v.x*3+v.y*7+i*13)%9
			var color = Color("1b535e" if wet else "4c413c").lightened(n*0.018)
			draw_colored_polygon(PackedVector2Array([a,b,b+depth,a+depth]),color)
			var d = depth*(0.43+n*0.042)
			draw_colored_polygon(PackedVector2Array([a,b,b+d,a+d]),Color("468891" if wet else "8a7450").darkened(n*0.034))

func _surface(v,tile,texture,tint):
	if not v in p.field.outlines:
		draw_texture_rect(texture,tile.grow(0.45),false,tint)
		return
	var border = p.field.outlines[v]
	var m = Transform2D(0.0,Vector2.ONE*cell,0.0,tile.position)
	draw_colored_polygon(m*border.points,tint,border.points,texture)
	for edge in border.edges:
		draw_polyline(m*edge[1],Color("d8ca8aa9"),1.8)

func _water(v,key):
	var links = 0
	for i in 4:
		var n = v+DIRS[i]
		if _key(n) in WATER or (not p.inside(n) and (i==0 or i==2)):
			links |= 1<<i
	var token = "water"+str(links)+str(key=="w")
	if not token in props:
		props[token] = painter.water(links,key=="w")
	return props[token]

func _road(v,tile,key):
	# Realistic dithered earth path edge blending instead of cartoon vector tubes.
	var c = tile.get_center()
	if key=="s":
		var connected = []
		for side in DIRS:
			if _key(v+side) in ROADS:
				connected.append(side)
		var across = Vector2.RIGHT if (NORTH in connected or SOUTH in connected) else Vector2.DOWN
		var along = across.orthogonal()
		for i in 5:
			var a = c+(along*(i-2)*0.18-across*0.28)*cell
			draw_line(a,a+across*cell*0.56,Color("594c3a"),cell*0.05)
			draw_line(a+along*cell*0.03,a+(across*0.56+along*cell*0.03)*cell,Color("bfb291"),cell*0.024)

func _bridge(v,tile):
	var vertical = _key(v+WEST) in WATER and _key(v+EAST) in WATER
	var scale = cell/48.0
	draw_set_transform(tile.get_center(),PI*0.5 if vertical else 0.0,Vector2.ONE*scale)
	draw_rect(Rect2(-24,-17,48,36),Color("45332b"))
	for i in 8:
		var x = -24+i*6
		draw_rect(Rect2(x,-15,5,31),Color("ab6843" if i%3 else "c88149"))
		draw_rect(Rect2(x,-15,1,30),Color("e5b670"))
		draw_rect(Rect2(x+3,i%4-9,1,11),Color("945534"))
	for y in [-17,14]:
		draw_rect(Rect2(-24,y,48,4),Color("663b29"))
		draw_rect(Rect2(-24,y,48,1),Color("ffc973"))
		for x in [-21,-7,7,21]:
			draw_rect(Rect2(x-2,y-4,5,8),Color("4f3027"))
			draw_rect(Rect2(x-2,y-5,5,3),Color("ecad58"))
	draw_set_transform(Vector2.ZERO)

func _stamp(v,tile,key,variant):
	var links = 0
	for i in 4:
		if _key(v+DIRS[i]) in ["#","G","C"]:
			links |= 1<<i
	var style = links if key=="#" else (variant%4 if key in ["T","^","g","m"] else 0)
	var r = Rect2(tile.position-Vector2(0,cell*0.25),Vector2(cell,cell*1.25))
	draw_texture_rect(scenery(key,style),r,false)

func _draw():
	draws+=1
	if not embedded:
		_backdrop()
	if p==null:
		return
	var cells=[]
	for y in p.size.y:
		for x in p.size.x:
			var v = Vector2i(x,y)
			if not p.inside(v):
				continue
			var tile = _tile(v)
			var key = _key(v)
			var variant = (x*7+y*13+x*y)%6
			cells.append([v,tile,key,variant])
			if v in p.field.outlines:
				_rim(v,tile,key)
			else:
				draw_rect(tile.grow(0.5),Color("72744b"))
	for item in cells:
		var v = item[0]
		var tile = item[1]
		var key = item[2]
		var variant = item[3]
		var symbol = key if key in ["p","w","~","r","s"] else ("~" if key=="=" else ("r" if key in ["G","B","C"] else "."))
		var height = p.field.height(v)
		var tint = SHADE[height]
		if key=="T":
			tint *= Color("98ad82")
		if key=="g":
			tint *= Color("d4deb4")
		if key in ["#","G","C","B","^"]:
			tint *= Color("d9d2c0")
		if key=="m":
			tint *= Color("9ab09e")
		_surface(v,tile,_water(v,key) if key in WATER else tiles[symbol+str(variant)],tint)
		_cliff(v,tile,key)
		if key=="s":
			_road(v,tile,key)
		elif key=="=":
			_bridge(v,tile)
		for side in DIRS:
			var n = v+side
			var step = height-p.field.height(n)
			var a = tile.get_center()+Vector2(side)*cell*0.49
			var d = Vector2(side).orthogonal()*cell*0.5
			if not p.inside(n):
				continue
			elif step>0:
				draw_line(a-d,a+d,Color("c7bf9575" if step==1 else "d6c79c99"),1.5)
			elif step<0 and side!=NORTH:
				draw_line(a-d,a+d,Color("3b2c1e88"),2.0 if step==-1 else 3.4)
	for item in cells:
		if item[2] in ["T","g","m","^","#","G","C","B"]:
			_stamp(item[0],item[1],item[2],item[3])
	var top_y = origin.y-p.field.max_height*rise-15
	for x in p.size.x:
		draw_string(face,Vector2(origin.x+x*cell,top_y),String.chr(65+x),1,cell,mini(16,int(cell*0.72)),Color("afbcab"))
	for y in p.size.y:
		draw_string(face,Vector2(origin.x-38,origin.y+(y+0.5)*cell+5),str(y+1),1,27,mini(16,int(cell*0.72)),Color("afbcab"))
