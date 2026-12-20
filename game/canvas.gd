extends Control
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
const Playback = preload("res://game/playback.gd")
const Effects = preload("res://game/effects.gd")
const Art = preload("res://game/art.gd")
const CombatRules = preload("res://game/combat_rules.gd")
const GOLD = Color("e8c45a")
const BRONZE = Color("7b8594")
const PAPER = Color("f0f0e6")
const JADE = Color("78b8d6")
const MUTED = Color("a6b0bd")
const RED = Color("d95838")
const INK = Color("101014")
const PANEL = Color("262d36")
const PANEL_ALT = Color("1b2026")
const EDGE = Color("4b5563")
const MAP_WINDOW = Rect2(0,87,1028,764)
const MAP_CENTER = Vector2(532,473)
const MAP_FIT = Vector2(922,688)
const MAX_CELL = 122.0
const NAMES = {"bow":"궁병","spear":"창병","horse":"기병","medic":"의원","cart":"수레","lord":"군주"}
var face: Font = SystemFont.new()
var bold: Font = SystemFont.new()
var title: Font = SystemFont.new()
var buttons = []
var ground = preload("res://game/landscape.gd").new()
var ground_draws:
	get: return ground.draws
var show_heights = false
var levels_layer = Node2D.new()
var levels_draws = 0
var levels_window = Rect2()
var levels_scale = 0.0
var fit_cache = {}
var facings = {}
var sprites = {}
var tiles = {}
var pack
var b
var cell = 78.0
var origin = Vector2(64,127)
var fit_cell = 78.0
var fit_origin = Vector2.ZERO
var panning = false
var mouse = Vector2.ZERO
var hover = Pack.INVALID
var selected = ""
var dest = Pack.INVALID
var reach = {}
var marked = {}
var threat = {}
var approaches = {}
var attack_area = {}
var inspected_threat = {}
var inspected_order = []
var direct_order = false
var inspect_id = ""
var clock_time = 0.0
var motion = null
var modal = ""
var action = ""
var target = ""
var fast = false
var reduced = false
var shake_offset = Vector2.ZERO
var shake_time = 0.0
var shake_power = 0.0
var flash_alpha = 0.0
var flash_color = Color.WHITE
var hitstop = 0.0

func visible_units():
	return b.units if motion==null else motion.units

func visible_occupant(v):
	if motion==null:
		return b.occupant(v)
	for id in motion.units:
		if motion.units[id].pos==v:
			return id
	return ""

func portrait(id,rect,mood=""):
	var image = pack.portrait(id,mood)
	if image:
		var wh = image.get_size()
		var scale_factor = minf(wh.x/rect.size.x,wh.y/rect.size.y)
		var crop = rect.size*scale_factor
		draw_texture_rect_region(image,rect,Rect2((wh-crop)/2,crop))
	elif id in visible_units():
		sprite(id,rect.get_center(),rect.size.x*1.1)
	else:
		var vis = pack.class_visual(pack.kind(id))
		draw_texture_rect(sprites["a"+vis+"idle"],rect,false)

func init_canvas():
	if ResourceLoader.exists("res://art/fonts/NeoDunggeunmo.ttf"):
		var retro: FontFile = load("res://art/fonts/NeoDunggeunmo.ttf")
		if retro != null:
			retro.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			retro.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			face = retro
			bold = retro
			title = retro
	elif OS.has_feature("web") and ResourceLoader.exists("res://art/fonts/GowunBatang-Regular.ttf"):
		face = load("res://art/fonts/GowunBatang-Regular.ttf")
		bold = load("res://art/fonts/GowunBatang-Bold.ttf")
		title = bold
	else:
		face.font_names = ["Malgun Gothic","Noto Sans CJK KR"]
		bold.font_names = face.font_names
		bold.font_weight = 700
		title.font_names = ["Batang","NanumMyeongjo","Malgun Gothic"]
		title.font_weight = 700
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.show_behind_parent = true
	add_child(ground)
	levels_layer.show_behind_parent = true
	levels_layer.hide()
	levels_layer.draw.connect(_draw_levels)
	add_child(levels_layer)
	for kind in NAMES:
		for prefix in ["a","e"]:
			for pose in Art.POSES:
				sprites[prefix+kind+pose] = Art.unit(kind,prefix=="e",pose,1)
				sprites[prefix+kind+pose+"2"] = Art.unit(kind,prefix=="e",pose,2)
				sprites[prefix+kind+pose+"3"] = Art.unit(kind,prefix=="e",pose,3)
	for symbol in [".","~","w","=","T","p","r","s"]:
		for i in 6:
			tiles[symbol+str(i)] = Art.tile(symbol,i)

func layout_board():
	facings.clear()
	var lift = pack.field.max_height*Pack.Field.RISE
	fit_cell = minf(MAX_CELL,minf(MAP_FIT.x/pack.size.x,MAP_FIT.y/(pack.size.y+lift)))
	fit_origin = MAP_CENTER - Vector2(pack.size.x,pack.size.y-lift)*fit_cell/2.0
	ground.configure(pack,fit_origin,fit_cell,tiles,face)
	levels_scale = 0.0
	panning = false
	reset_view()

func reset_view():
	cell = fit_cell
	place_view(fit_origin)

func place_view(next_origin):
	# Move the cached canvas item as a whole, keeping all tactical layers
	# in the same coordinates without rebuilding any ground textures.
	var zoom = cell/fit_cell
	var centered = MAP_CENTER+(fit_origin-MAP_CENTER)*zoom
	var board = Vector2(pack.size.x,pack.size.y+pack.field.max_height*Pack.Field.RISE)*cell
	var travel = (board-MAP_FIT).max(Vector2.ZERO)*0.5
	origin = next_origin.clamp(centered-travel,centered+travel)
	ground.scale = Vector2.ONE*zoom
	ground.position = origin-fit_origin*zoom
	levels_layer.position = origin
	var view = Rect2((MAP_WINDOW.position-origin)/cell,MAP_WINDOW.size/cell)
	if cell!=levels_scale or not levels_window.encloses(view):
		# Keep a three-cell margin so small camera movements only translate the layer.
		levels_window = view.grow(3.0)
		levels_scale = cell
		levels_layer.queue_redraw()
	hover = tile_at(mouse)
	queue_redraw()

func zoom_at(factor,anchor):
	var local = (anchor-origin)/cell
	cell = clampf(cell*factor,fit_cell,MAX_CELL)
	place_view(anchor-local*cell)

func frame_tiles(cells):
	if cell<=fit_cell or cells.is_empty():
		return
	var region = Rect2(pack.field.top(cells.front()),Vector2.ONE)
	for tile in cells:
		region = region.merge(Rect2(pack.field.top(tile),Vector2.ONE))
	var view = Rect2(origin+region.position*cell,region.size*cell)
	if MAP_WINDOW.encloses(view.grow(cell*0.21)):
		return
	cell = maxf(fit_cell,minf(cell,minf(MAP_FIT.x/region.size.x,MAP_FIT.y/region.size.y)))
	place_view(MAP_CENTER-region.get_center()*cell)

func tile_at(pos):
	return pack.field.pick((pos-origin)/cell) if pack!=null and MAP_WINDOW.has_point(pos) else Pack.INVALID

func box(x,y,w,h,c,border=null):
	var r = Rect2(x,y,w,h)
	draw_rect(r,c)
	if border != null:
		draw_rect(r,border,false,1.0)

# Classic 1998 KOEI Win98 3D raised bevel window frame (crisp pixel borders, no modern flat style).
func panel(x,y,w,h,bg=PANEL,outer=BRONZE,ornate=true):
	var r = Rect2(x,y,w,h)
	draw_rect(r,bg)
	var hi = Color("7d8899") if bg == PANEL else Color("586270")
	var lo = Color("0d0f14")
	draw_rect(Rect2(x,y,w,2),hi)
	draw_rect(Rect2(x,y,2,h),hi)
	draw_rect(Rect2(x,y+h-2,w,2),lo)
	draw_rect(Rect2(x+w-2,y,2,h),lo)
	draw_rect(r,INK,false,1.0)
	if w>24 and h>24:
		var inner = r.grow(-4)
		draw_rect(Rect2(inner.position.x,inner.position.y,inner.size.x,1),lo)
		draw_rect(Rect2(inner.position.x,inner.position.y,1,inner.size.y),lo)
		draw_rect(Rect2(inner.position.x,inner.end.y-1,inner.size.x,1),EDGE)
		draw_rect(Rect2(inner.end.x-1,inner.position.y,1,inner.size.y),EDGE)
	if ornate and w>=64 and h>=64:
		for pt in [Vector2(x+4,y+4),Vector2(x+w-6,y+4),Vector2(x+4,y+h-6),Vector2(x+w-6,y+h-6)]:
			draw_rect(Rect2(pt,Vector2(3,3)),outer)

# Classic JoJo-den alignment bar: Blue (왕도/충의, -100) <-> Red (패도/간웅, +100).
func alignment_bar(x,y,w,h,val:int):
	var r = Rect2(x,y,w,h)
	draw_rect(r,INK)
	var mid = x + w * 0.5
	var ratio = clampf(float(val) / 100.0, -1.0, 1.0)
	if ratio < 0.0:
		var fw = (w * 0.5 - 2.0) * absf(ratio)
		draw_rect(Rect2(mid - fw, y + 2, fw, h - 4), Color("2e6da4"))
	elif ratio > 0.0:
		var fw = (w * 0.5 - 2.0) * ratio
		draw_rect(Rect2(mid, y + 2, fw, h - 4), Color("b83b2a"))
	draw_line(Vector2(mid, y - 2), Vector2(mid, y + h + 2), GOLD, 2.0)
	draw_rect(r, BRONZE, false, 1.2)

func txt(s,x,y,sz=20,c=PAPER,w=0,align=0,f=null):
	var font = face if f == null else f
	var text = str(s)
	if w > 0:
		var key = "%d.%d.%d "%[font.get_instance_id(),sz,w]+text
		if key in fit_cache:
			text = fit_cache[key]
		else:
			if fit_cache.size()>1024:
				fit_cache.clear()
			if font.get_string_size(text,0,-1,sz).x>w:
				var lo = 0
				var hi = text.length()
				while hi-lo>1:
					var mid = (lo+hi)>>1
					if font.get_string_size(text.left(mid)+"…",0,-1,sz).x>w:
						hi = mid
					else:
						lo = mid
				text = text.left(lo)+"…"
			fit_cache[key] = text
	draw_string(font,Vector2(x,y),text,align,w if w>0 else -1,sz,c)

func paragraph(s,x,y,w,sz=19,c=PAPER):
	draw_multiline_string(face,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,w,sz,-1,c,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)

func button(id,s,x,y,w,h=42,accent=false,disabled=false):
	var r = Rect2(x,y,w,h)
	var hot = r.has_point(mouse) and not disabled
	var bg = Color("8c2b20") if accent else Color("38414f")
	var hi = Color("d4624c") if accent else Color("7c8899")
	var lo = Color("3b0f0a") if accent else Color("14181f")
	if disabled:
		bg = Color("22272e")
		hi = Color("343b45")
		lo = Color("101317")
	elif hot:
		bg = bg.lightened(0.16)
		hi = GOLD
	draw_rect(r,bg)
	draw_rect(Rect2(x+1,y+1,w-2,2),hi)
	draw_rect(Rect2(x+1,y+1,2,h-2),hi)
	draw_rect(Rect2(x+1,y+h-3,w-2,2),lo)
	draw_rect(Rect2(x+w-3,y+1,2,h-2),lo)
	draw_rect(r,GOLD if hot else INK,false,1.0)
	txt(s,x+1,y+h/2.0+8,18,INK,w,1,bold)
	txt(s,x,y+h/2.0+7,18,MUTED if disabled else (Color("fff6cc") if accent or hot else PAPER),w,1,bold)
	if not disabled:
		buttons.append([r,id])

func point(v):
	return origin + (pack.field.top(v)+Vector2(0.5,0.5))*cell

func tile_rect(v):
	return Rect2(origin + pack.field.top(v)*cell,Vector2.ONE*cell)

# Use the same coast as the ground and hit testing for all tactical highlights.
func _paint_cell(v,color,inset=0.0,border=0.0,layer=null):
	var tile = tile_rect(v).grow(-inset)
	if layer==null:
		layer=self
	else:
		tile.position-=origin
	if not v in pack.field.outlines:
		if border==0.0:
			layer.draw_rect(tile,color)
		else:
			layer.draw_rect(tile,color,false,border)
		return
	var points = Transform2D(0.0,tile.size,0.0,tile.position)*pack.field.outlines[v].points
	if border==0.0:
		layer.draw_colored_polygon(points,color)
	else:
		points.append(points[0])
		layer.draw_polyline(points,color,border)

func sprite(id,center,side,done=false,pose="idle",modulate_color=Color.WHITE,facing=null):
	var enemy = visible_units()[id].ai!=""
	var tex: Texture2D = pack.custom_sprite(id, pose)
	if tex == null:
		var k = pack.kind(id)
		var vis = pack.class_visual(k)
		var tier = pack.class_tier(k)
		var key = ("e" if enemy else "a") + vis + pose + ("" if tier <= 1 else str(tier))
		tex = sprites[key]
	var r = Rect2(center-Vector2.ONE*side/2.0,Vector2.ONE*side)
	var flip = enemy if facing==null else facing
	if flip:
		r.size.x = -r.size.x
	draw_texture_rect(tex,r,false,(Color("9daca1") if done else Color.WHITE)*modulate_color)

func _cursor_brackets(v, color, width = 2.5):
	var r = tile_rect(v).grow(-2)
	var L = minf(cell * 0.24, 16.0)
	var p = r.position
	var e = r.end
	draw_line(p, p + Vector2(L, 0), color, width)
	draw_line(p, p + Vector2(0, L), color, width)
	draw_line(Vector2(e.x, p.y), Vector2(e.x - L, p.y), color, width)
	draw_line(Vector2(e.x, p.y), Vector2(e.x, p.y + L), color, width)
	draw_line(Vector2(p.x, e.y), Vector2(p.x + L, e.y), color, width)
	draw_line(Vector2(p.x, e.y), Vector2(p.x, e.y - L), color, width)
	draw_line(e, e - Vector2(L, 0), color, width)
	draw_line(e, e - Vector2(0, L), color, width)

func _draw_fog():
	if b == null or not b.fog.active:
		return
	var dirs = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var feather = cell * 0.22
	for y in pack.size.y:
		for x in pack.size.x:
			var v = Vector2i(x, y)
			if not pack.inside(v):
				continue
			var st = b.fog.state_at(v)
			if st == 0:
				_paint_cell(v, Color("090706f4"), -0.5)
			elif st == 1:
				_paint_cell(v, Color("0d0a088a"), -0.5)
			# Soft edge feathering where visible/explored meets darker fog
			if st > 0:
				var tr = tile_rect(v)
				for side in dirs:
					var n = v + side
					if pack.inside(n) and b.fog.state_at(n) < st:
						var shade = Color("09070672" if b.fog.state_at(n) == 0 else "0d0a0844")
						if side == Vector2i.UP:
							draw_rect(Rect2(tr.position, Vector2(tr.size.x, feather)), shade)
						elif side == Vector2i.DOWN:
							draw_rect(Rect2(Vector2(tr.position.x, tr.end.y - feather), Vector2(tr.size.x, feather)), shade)
						elif side == Vector2i.LEFT:
							draw_rect(Rect2(tr.position, Vector2(feather, tr.size.y)), shade)
						else:
							draw_rect(Rect2(Vector2(tr.end.x - feather, tr.position.y), Vector2(feather, tr.size.y)), shade)
	for fl in b.fog.flares:
		var fc = point(fl.pos)
		draw_arc(fc, cell * 0.42, 0, TAU, 28, Color(GOLD, 0.72), 2.0)
		diamond(fc, cell * 0.10, GOLD)

func diamond(center,r,c):
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-r),center+Vector2(r,0),center+Vector2(0,r),center+Vector2(-r,0)]),c)

func _flag(v,lit):
	var pos = point(v)
	var s = cell/78.0
	draw_set_transform(pos,0,Vector2.ONE*s)
	box(-25,16,50,12,Color("554a3c"))
	box(-21,10,42,13,Color("a69273"))
	box(-17,-13,34,27,Color("695949"))
	for i in 4:
		for j in 3:
			box(-16+j*11,-12+i*7,10,6,Color("ae9976") if (i+j)%2 else Color("c1aa80"))
	box(-6,-1,12,15,Color("493b30"))
	box(-22,-17,44,6,Color("513b2e"))
	for x in [-20,-8,4,16]:
		box(x,-23,6,8,Color("7b6144"))
	if lit:
		diamond(Vector2(0,-25),13,Color("e34d1e"))
		diamond(Vector2(1,-23),8,Color("ffdc58"))
	else:
		diamond(Vector2(0,-26),10,INK)
		diamond(Vector2(0,-26),6,GOLD)
	draw_set_transform(Vector2.ZERO)

func _draw_levels():
	levels_draws+=1
	var colors = [Color("549ab4"),Color("73bd8c"),Color("e9c262"),Color("ee924c"),Color("ce6356")]
	var sz = clampf(cell*0.32,10.0,21.0)
	var font_size = mini(16,int(sz*0.8))
	var start = Vector2i(levels_window.position.floor()).max(Vector2i.ZERO)
	var end = Vector2i(levels_window.end.ceil()).min(pack.size)
	for y in range(start.y,end.y):
		for x in range(start.x,end.x):
			var v = Vector2i(x,y)
			if not pack.inside(v):
				continue
			var pos = pack.field.top(v)*cell
			var z = pack.field.height(v)
			_paint_cell(v,Color(colors[z],0.26),0,0,levels_layer)
			_paint_cell(v,Color("192d2bb0"),0.5,1.3,levels_layer)
			for side in Pack.Field.DIRECTIONS:
				var n = v+side
				if pack.inside(n) and z-pack.field.height(n)>1:
					var edge = pos+Vector2.ONE*cell*0.5+Vector2(side)*cell*0.47
					var d = Vector2(side).orthogonal()*cell*0.49
					levels_layer.draw_line(edge-d,edge+d,RED,3.0)
			var blocked = pack.terrain(v).cost==null
			var margin = minf(cell*0.1,6.0) if v in pack.field.outlines else 1.0
			var tip = pos+Vector2(cell-margin-sz,margin+1)
			levels_layer.draw_rect(Rect2(tip,Vector2.ONE*sz),Color("172729e2"))
			levels_layer.draw_string(bold,tip+Vector2(0,sz*0.79),"×" if blocked else str(z),1,sz,font_size,RED if blocked else PAPER)

func _cell_corners(v, color, length_ratio = 0.22, width = 2.0):
	var r = tile_rect(v).grow(-3)
	var L = clampf(cell * length_ratio, 4.0, 12.0)
	var p = r.position
	var e = r.end
	draw_line(p, p + Vector2(L, 0), color, width)
	draw_line(p, p + Vector2(0, L), color, width)
	draw_line(Vector2(e.x, p.y), Vector2(e.x - L, p.y), color, width)
	draw_line(Vector2(e.x, p.y), Vector2(e.x, p.y + L), color, width)
	draw_line(Vector2(p.x, e.y), Vector2(p.x + L, e.y), color, width)
	draw_line(Vector2(p.x, e.y), Vector2(p.x, e.y - L), color, width)
	draw_line(e, e - Vector2(L, 0), color, width)
	draw_line(e, e - Vector2(0, L), color, width)

func _selected_attack_rim() -> Dictionary:
	var rim = {}
	if selected == "" or not reach.has("costs") or not selected in b.units:
		return rim
	var r = pack.stats(selected).range
	if r == null:
		return rim
	var pat = b.attack_pattern(selected)
	var no_move_atk = bool(pack.class_info(pack.kind(selected)).get("noMoveAttack", false))
	var sources = [b.units[selected].pos] if no_move_atk else reach.costs.keys()
	for src in sources:
		for tile in b.ring(src, r, true, pat):
			if tile in reach.costs or tile in rim:
				continue
			if pack.terrain(tile).cost != null and pack.field.in_range(src, tile, r, true, pat):
				rim[tile] = true
	return rim

func _board_base():
	levels_layer.visible = show_heights and motion==null
	if motion==null:
		if pack.rules().get("zoc",false) and (not inspected_order.is_empty() or not threat.is_empty()):
			for v in b.zoc_tiles(false):
				_paint_cell(v,Color("38b6ff52"),2)
				_paint_cell(v,Color("9be7ffcc"),2.5,2.0)
		var danger = inspected_threat if not inspected_order.is_empty() else threat
		for v in danger:
			_paint_cell(v,Color("d9302568"),2)
			_paint_cell(v,Color("ff8a80e0"),2.5,2.0)
			var dr = tile_rect(v).grow(-5)
			draw_line(dr.position, dr.end, Color("ffb3ab66"), 1.5)
		if dest==Pack.INVALID and reach.has("costs"):
			var zoc_stops = reach.get("zoc_stops",{})
			# 1. Outer attackable range from reachable tiles (classic SRPG red band)
			for v in _selected_attack_rim():
				_paint_cell(v,Color("e539356e"),1.5)
				_paint_cell(v,Color("ff9e9ee8"),2.0,2.0)
			# 2. Reachable movement tiles (high-visibility classic blue + crisp inner border)
			for v in reach.costs:
				if v in zoc_stops:
					_paint_cell(v,Color("ef6c0082"),1.5)
					_paint_cell(v,Color("ffd54ff0"),2.0,2.5)
					diamond(point(v),cell*0.12,Color("ffe082"))
				else:
					_paint_cell(v,Color("1e88e578"),1.5)
					_paint_cell(v,Color("9be7fff0"),2.0,2.0)
					_cell_corners(v, Color("ffffffcc"), 0.18, 1.5)
	for key in b.state.tile_effects:
		var eff = b.state.tile_effects[key]
		if eff.get("type","") == "burning":
			var bv = Pack.coord(key)
			if pack.inside(bv):
				_paint_cell(bv,Color("e3562248"),2)
				diamond(point(bv)+Vector2(0,-cell*0.14),cell*0.16,Color("ff7a2e"))
				diamond(point(bv)+Vector2(0,-cell*0.12),cell*0.09,Color("ffe26a"))

	var w = pack.battle.win
	if w.get("type")=="defend":
		for at in w.stores:
			var tile = tile_rect(Pack.coord(at))
			var color = GOLD if at in b.stores else RED
			var image = ground.scenery("store" if at in b.stores else "ruin")
			draw_texture_rect(image,Rect2(tile.position-Vector2(0,cell*0.25),Vector2(cell,cell*1.25)),false)
			_paint_cell(Pack.coord(at),color,3,2)
			var c = tile.get_center()
			diamond(c+Vector2(0,cell*0.21),cell*0.22,INK)
			txt("倉" if at in b.stores else "灰",tile.position.x,c.y+cell*0.29,int(cell*0.23),color,cell,1,title)
	elif w.get("type") != "rout" and w.has("at"):
		_exit_marker(Pack.coord(w.at))
		if w.get("type")=="choice":
			_exit_marker(Pack.coord(w.exit))
			_paint_cell(Pack.coord(w.at),GOLD,2,2)
	for e in pack.battle.events:
		if str(e.get("trigger","interact")) != "interact":
			continue
		_flag(Pack.coord(e.at),e.id in (motion.fired if motion!=null and motion.walking() else b.fired))
		if action == "event" and e.at == Pack.label(dest):
			for f in e.effects:
				if f.op == "reinforce":
					for at in [f.at]+f.get("fallback",[]):
						_paint_cell(Pack.coord(at),RED,4,4)

func _exit_marker(exit):
	if pack.battle.map[exit.y][exit.x]=="G":
		_paint_cell(exit,GOLD,1,2)
		return
	_paint_cell(exit,Color("2e7765ab"),3)
	_paint_cell(exit,Color("ffe79f"),3,3)
	var c = point(exit)
	for i in [-1,1]:
		var dx = Vector2(i*cell*0.095,0)
		draw_polyline(PackedVector2Array([c+dx+Vector2(-0.08,-0.18)*cell,c+dx+Vector2(0.08,0)*cell,c+dx+Vector2(-0.08,0.18)*cell]),PAPER,cell*0.063)

func _target_badge(id,c,mode,strong):
	var color = RED if mode=="attack" else JADE
	var w = 4.0 if strong else 2.0
	_paint_cell(dest if id==selected and dest!=Pack.INVALID else b.units[id].pos,color,3,w)
	var pin = c+Vector2(cell*0.33,-cell*0.31)
	var size_ = minf(cell*0.17,12)
	diamond(pin,size_,INK)
	var dx = Vector2.RIGHT*size_*0.49
	var dy = Vector2.DOWN*size_*0.49
	if mode=="attack":
		dx=dx.rotated(PI/4)
		dy=dy.rotated(PI/4)
	draw_line(pin-dx,pin+dx,color,2.2)
	draw_line(pin-dy,pin+dy,color,2.2)

func _unit(id):
	var u = visible_units()[id]
	var c = point(u.pos)
	var enemy = u.ai != ""
	var team = Color("bd4834") if enemy else Color("1f5fa2")
	var done = not enemy and u.used
	var flip = facings.get(id,enemy)
	var center = c
	var frame = null
	var alpha = 1.0
	if motion!=null and (id==motion.actor or id in motion.impacts or id==motion.focus()):
		frame = motion.pose(id)
		if id==motion.actor and motion.walking():
			var i = motion.moving_step()
			var a = motion.path[i]
			var t = motion.moving_position().distance_to(Vector2(a))
			c = point(a).lerp(point(motion.path[i+1]),t)
			Effects.dust(self,c,frame.dir,motion.elapsed*7.0,pack.kind(id))
		if not is_zero_approx(frame.dir.x):
			flip = frame.dir.x<0
		center = c+frame.offset*cell
		alpha = frame.alpha
		done = false
		if frame.arm and motion.active.style=="horse" and frame.power>0.1:
			Effects.dust(self,center,frame.dir,motion.elapsed*9.0,"horse")
	draw_set_transform(center,0,Vector2(1,0.34))
	draw_circle(Vector2(0,cell*0.62),cell*0.26,Color("08060475")*Color(1,1,1,alpha))
	draw_set_transform(Vector2.ZERO)
	var m = center-Vector2(0,cell*0.04)
	if frame!=null:
		sprite(id,m,cell*1.02,false,frame.key,Color(frame.color,alpha),flip)
	else:
		sprite(id,m,cell*1.02,done,"idle",Color("8c867b") if done else Color.WHITE,flip)
	if alpha<0.70:
		return
	var w = cell*0.64
	var y = c.y+cell*0.39
	var hp_max = pack.stats(id).hp
	var bar_h = clampf(cell*0.065, 3.0, 5.0)
	box(c.x-w/2-1,y-1,w+2,bar_h+2,Color("0c0907"))
	if motion!=null and id in motion.impacts:
		var event = motion.impacts[id]
		var lag = smoothstep(0.065,0.38,motion.elapsed-event.time)
		var trail = lerpf(event.hit.before,event.hit.hp,lag)
		box(c.x-w/2,y,w*trail/hp_max,bar_h,Color("e5c16a"))
	box(c.x-w/2,y,w*u.hp/hp_max,bar_h,Color("c83e2b") if enemy else Color("3ca35a"))
	var st = u.get("statuses",{})
	if not st.is_empty():
		var badge_map = {"confused":"혼","taunted":"도","rooted":"묶","paralyzed":"마","atk_up":"↑","def_up":"방"}
		var first_st = st.keys().front()
		var tag = badge_map.get(first_st,"!")
		var bp = c+Vector2(cell*0.28,cell*0.18)
		box(bp.x-10,bp.y-10,20,20,Color("3c1c1a") if first_st in ["confused","taunted","rooted","paralyzed"] else Color("1c3a32"),GOLD)
		txt(tag,bp.x-10,bp.y+5,13,GOLD,20,1,bold)
	if dest==Pack.INVALID and id in approaches:
		_target_badge(id,c,approaches[id].action,hover==u.pos)
	elif id in marked and action in ["","heal","attack"] and (target=="" or id==target):
		if id!=selected or dest==u.pos:
			_target_badge(id,c,marked[id],true)

func preview_stop():
	if dest!=Pack.INVALID:
		return dest
	if not approaches.is_empty() and pack.inside(hover):
		var id = b.occupant(hover)
		if id in approaches:
			return approaches[id].dest
	return hover

func _draw_preview(stop):
	if not reach.has("costs") or not stop in reach.costs:
		return
	var route = Battle.route(reach.prev,stop)
	for i in range(1,route.size()):
		var a = point(route[i-1])
		var z = point(route[i])
		var d = (z-a).normalized()
		draw_line(a,z,Color("604826"),5)
		draw_line(a,z,Color("ffea96"),3)
		var mid = a.lerp(z,0.58)
		draw_polyline(PackedVector2Array([mid-d.rotated(0.65)*8,mid,mid-d.rotated(-0.65)*8]),PAPER,3)
	if dest!=Pack.INVALID and target!="" and target!=selected:
		var a = point(dest)
		var z = point(b.units[target].pos)
		draw_dashed_line(a,z,JADE if action=="heal" else RED,3,7)
	if not attack_area.is_empty() and action in ["","skill"]:
		var sk = CombatRules.skill_def(pack,selected,target) if action=="skill" else {}
		var aid = action=="skill" and int(sk.get("power",0))>0
		var fill_tone = Color("2ecc717a") if aid else Color("ff3b307a")
		var rim_tone = Color("b8ffd4f2") if aid else Color("ffc7bdf2")
		for v in attack_area.open:
			_paint_cell(v,fill_tone,1.5)
			_paint_cell(v,rim_tone,2.0,2.5)
			_cell_corners(v, Color("ffffffdd"), 0.20, 1.8)
		for v in attack_area.blocked:
			var center = point(v)
			var d = Vector2(0.19,0.19)*cell
			draw_circle(center,d.x,Color("25302c88"))
			draw_line(center-d*0.52,center+d*0.52,Color("ecd7b1"),2)
		if hover in attack_area.obstacles:
			var barrier = attack_area.obstacles[hover]
			var from = point(dest)
			var to = point(hover)
			var hit = from.lerp(to,0.5) if barrier==hover else point(barrier)
			draw_dashed_line(from,hit,Color("ffedb1"),3,7)
			draw_dashed_line(hit,to,Color("e478669c"),2,5)
			var radius = clampf(cell*0.18,6,19)
			draw_circle(hit,radius,Color("611f1b"))
			draw_arc(hit,radius,0,TAU,32,RED,2.5)
			var arm = Vector2(0.42,0.42)*radius
			draw_line(hit-arm,hit+arm,PAPER,2.5)
			draw_line(hit-arm.orthogonal(),hit+arm.orthogonal(),PAPER,2.5)

func barrier_text(v):
	var barrier = attack_area.obstacles[v]
	if barrier==v:
		return "절벽  ·  높이 차 %d"%absi(pack.field.height(dest)-pack.field.height(v))
	return "%s %s에서 시야 차단"%[Pack.label(barrier),pack.terrain(barrier).name]

func _draw_intent():
	var path = inspected_order[2]
	var victim = inspected_order[1]
	_paint_cell(path[0],GOLD,2,3)
	for i in range(1,path.size()):
		var a = point(path[i-1])
		var z = point(path[i])
		draw_line(a,z,Color("832e23"),6)
		draw_line(a,z,Color("ffda9d"),2.5)
		diamond(z,4,GOLD)
	if path.size()>1:
		_paint_cell(path.back(),GOLD,3,3)
	if victim!="":
		var to = point(b.units[victim].pos)
		draw_dashed_line(point(path.back()),to,Color("ffefb8"),4,8)
		_target_badge(victim,to,"attack",true)

func _damage_numbers():
	for id in motion.impacts:
		var event = motion.impacts[id]
		var t = clampf((motion.elapsed-event.time)/0.52,0,1)
		if t>=1:
			continue
		var pos = point(event.pos)-Vector2(0,cell*(0.30+0.40*t))
		var is_miss = bool(event.hit.get("miss",false))
		var is_crit = bool(event.hit.get("crit",false))
		var is_kill = int(event.hit.get("hp", 1)) == 0
		var value = "회피" if is_miss else (("%+d!" if is_crit else "%+d") % event.hit.amount)
		var tint = MUTED if is_miss else (GOLD if is_crit else (JADE if event.hit.amount>0 else Color("fff1d1")))
		var alpha = 1-smoothstep(0.68,1.0,t)
		var sz = int(clampf(cell*0.42,18,32)+6*sin(PI*minf(1,t*3)))
		for off in [Vector2(0,2),Vector2(2,0),Vector2(-2,0),Vector2(0,-2)]:
			txt(value,pos.x-55+off.x,pos.y+off.y,sz,Color(INK,alpha),110,1,bold)
		txt(value,pos.x-55,pos.y,sz,Color(tint,alpha),110,1,bold)
		if is_kill and not is_miss:
			var ky = pos.y - sz - 2
			for off in [Vector2(0,2),Vector2(2,0),Vector2(-2,0),Vector2(0,-2)]:
				txt("격파!",pos.x-55+off.x,ky+off.y,22,Color(INK,alpha),110,1,bold)
			txt("격파!",pos.x-55,ky,22,Color(GOLD,alpha),110,1,bold)

func draw_board():
	if not shake_offset.is_zero_approx():
		draw_set_transform(shake_offset)
	_board_base()
	if not inspected_order.is_empty():
		_draw_intent()
	var stop = preview_stop()
	if selected!="" and selected in b.units:
		_draw_preview(stop)
		_cursor_brackets(b.units[selected].pos,GOLD,3.0)
	if pack.inside(hover) and modal=="" and motion==null:
		_cursor_brackets(hover,PAPER,2.2)
	var units = visible_units()
	var focus = motion.focus() if motion!=null else ""
	for id in units:
		if id!=focus and b.fog.unit_visible(units, id):
			_unit(id)
	if focus in units and b.fog.unit_visible(units, focus):
		_unit(focus)
	_draw_fog()
	Effects.weather_fx(self)
	if motion!=null:
		Effects.action(self)
		_damage_numbers()
		if motion.active!=null and not motion.walking():
			var ex = motion.active
			var tag = ""
			if ex.counter:
				tag = "반격"
			elif motion.command=="skill":
				tag = str(CombatRules.skill_def(pack,motion.actor).get("name","책략"))
			if tag!="" and motion.elapsed>=ex.start and motion.elapsed<ex.impact+0.18:
				var anchor = point(ex.from)
				var offset = -1 if ex.to.x>ex.from.x else 1
				var x = clampf(anchor.x+offset*cell*0.68-44,13,940)
				var y = maxf(96,anchor.y-cell*0.79)
				box(x,y,88,28,INK,GOLD)
				txt(tag,x,y+20,16,GOLD,88,1,bold)
		if not shake_offset.is_zero_approx():
			draw_set_transform(Vector2.ZERO)
		if flash_alpha > 0.01:
			draw_rect(MAP_WINDOW, Color(flash_color, flash_alpha))
		return
	if selected!="" and stop in reach.costs and stop!=b.units[selected].pos:
		var flip = b.units[selected].pos.x>stop.x
		if target!="" and target!=selected:
			flip = b.units[target].pos.x<stop.x
		var c = point(stop)
		_paint_cell(stop,GOLD,3,3)
		sprite(selected,c-Vector2(0,cell*0.072),cell*1.04,false,"idle",Color(1,1,1,0.62),flip)
		if selected in marked and action in ["","heal"]:
			_target_badge(selected,c,"heal",true)
	if action=="skill":
		var sk_info = CombatRules.skill_def(pack,selected,target)
		var kind = "heal" if int(sk_info.get("power",0))>0 else "attack"
		for id in b.skill_targets(selected,dest,target):
			_target_badge(id,point(dest if id==selected else b.units[id].pos),kind,true)
	if not shake_offset.is_zero_approx():
		draw_set_transform(Vector2.ZERO)
	if flash_alpha > 0.01:
		draw_rect(MAP_WINDOW, Color(flash_color, flash_alpha))

# Classic 1998 JoJo-den floating command menu right next to the unit on the battlefield (v2).
func draw_inline_menu():
	if not pack.is_v2() or modal != "" or motion != null or b == null or b.phase != "ally" or selected == "" or dest == Pack.INVALID:
		return
	var anchor = point(dest)
	if action in ["attack", "heal"] and target != "" and target in b.units:
		anchor = point(b.units[target].pos)
	var pw = 176.0 if action == "" else 224.0
	var right_x = anchor.x + cell * 0.62
	var left_x = anchor.x - cell * 0.62 - pw
	var prefer_left = right_x + pw > MAP_WINDOW.end.x - 10.0
	if not prefer_left and action == "":
		# Avoid covering a marked enemy/ally on the immediate right tile
		for mid in marked:
			if mid in b.units and b.units[mid].pos.x > dest.x and absi(b.units[mid].pos.y - dest.y) <= 1:
				prefer_left = left_x >= 14.0
				break
	var px = left_x if prefer_left else right_x
	px = clampf(px, 14.0, MAP_WINDOW.end.x - pw - 10.0)
	if action == "":
		var items = []
		var evt = b.event_at(selected, dest)
		if not evt.is_empty():
			items.append(["event", str(evt.label), true, false])
		var atk_ids = marked.keys().filter(func(k): return marked[k] == "attack")
		var heal_ids = marked.keys().filter(func(k): return marked[k] == "heal")
		if not atk_ids.is_empty():
			items.append(["quick_attack", "공격 (%d)" % atk_ids.size(), true, false])
		if not heal_ids.is_empty():
			items.append(["quick_heal", "치료 (%d)" % heal_ids.size(), false, false])
		if pack.is_v2():
			for sid in CombatRules.known_skills(pack, selected):
				var sk = CombatRules.skill_def(pack, selected, sid)
				var ok = not b.skill_targets(selected, dest, sid).is_empty()
				items.append(["skill:" + sid, "%s %dMP" % [str(sk.name), int(sk.get("mp", 0))], false, not ok])
		elif pack.level > 1 and pack.kind(selected) in Battle.SKILLS:
			var lsk = Battle.SKILLS[pack.kind(selected)]
			items.append(["skill", str(lsk[0]), false, b.skill_targets(selected, dest).is_empty()])
		if b.can_drink(selected):
			items.append(["potion", "소모품 ×%d" % b.consumable_count(), false, false])
		items.append(["wait", "대기", atk_ids.is_empty() and evt.is_empty(), false])
		items.append(["back", "취소", false, false])
		var ph = 14.0 + items.size() * 34.0
		var py = clampf(anchor.y - ph * 0.5, MAP_WINDOW.position.y + 8.0, MAP_WINDOW.end.y - ph - 8.0)
		panel(px, py, pw, ph, PANEL, GOLD, false)
		for i in items.size():
			var it = items[i]
			button(it[0], it[1], px + 8, py + 8 + i * 34, pw - 16, 30, it[2], it[3])
	else:
		var ph = 114.0 if action == "attack" else 84.0
		var py = clampf(anchor.y - ph * 0.5, MAP_WINDOW.position.y + 8.0, MAP_WINDOW.end.y - ph - 8.0)
		panel(px, py, pw, ph, PANEL, GOLD, false)
		if action == "attack" and target in b.units:
			var det = b.forecast_detail(selected, dest, target)
			txt("%s 공격" % b.name_of(target), px + 10, py + 24, 17, GOLD, pw - 20, 0, bold)
			txt("피해 %d  명중%d%%  치명%d%%" % [det.damage, det.hit_pct, det.crit_pct], px + 10, py + 48, 15, PAPER, pw - 20)
			txt("반격 %d" % det.counter if det.counter > 0 else "반격 없음", px + 10, py + 68, 15, RED if det.counter > 0 else JADE, pw - 20)
		elif action == "skill":
			var sk = CombatRules.skill_def(pack, selected, target)
			txt("책략 · " + str(sk.get("name", "책략")), px + 10, py + 28, 17, GOLD, pw - 20, 0, bold)
		elif action == "heal" and target in b.units:
			txt("%s 치료 (+10)" % b.name_of(target), px + 10, py + 28, 17, JADE, pw - 20, 0, bold)
		elif action == "potion":
			txt("소모품 사용", px + 10, py + 28, 17, JADE, pw - 20, 0, bold)
		else:
			txt("행동 실행", px + 10, py + 28, 17, GOLD, pw - 20, 0, bold)
		button("confirm", "실행", px + 8, py + ph - 38, pw * 0.56 - 10, 30, true)
		button("back", "취소", px + pw * 0.56 + 4, py + ph - 38, pw * 0.44 - 12, 30)
