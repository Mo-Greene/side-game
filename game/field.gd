extends RefCounted

# A rectangular address space can contain holes, islands and disconnected
# scenery. All combat rules use these same compiled terrain and sight layers.
const MAX_HEIGHT = 4
const RISE = 0.105
const VOID = "_"
const BLOCK = 20
const DIRECTIONS = [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]
var size = Vector2i.ZERO
var levels = PackedByteArray()
var screens = PackedByteArray()
var mask = PackedByteArray()
var ramps = PackedByteArray()
var max_height = 0
var layered = false
var check_sight = false
var active_count = 0
var outlines = {}

func load_map(stage,legend):
	active_count = 0
	max_height = 0
	check_sight = false
	outlines.clear()
	size = Vector2i(stage.map[0].length(),stage.map.size())
	var count = size.x*size.y
	mask.resize(count)
	levels.resize(count)
	ramps.resize(count)
	screens.resize(count)
	layered = stage.has("heights")
	if layered and (not stage.heights is Array or stage.heights.size()!=size.y):
		return "높이 지도의 행 수를 지형과 맞추세요."
	for y in size.y:
		var row = stage.map[y]
		if not row is String or row.length()!=size.x:
			return "지도 행 길이가 다릅니다."
		var heights = stage.heights[y] if layered else "0".repeat(size.x)
		if not heights is String or heights.length()!=size.x:
			return "%d행의 높이 칸 수가 다릅니다."%(y+1)
		for x in size.x:
			var key = row[x]
			if not key in legend:
				return "알 수 없는 지형 "+key
			var index = "01234".find(heights[x])
			if index<0:
				return "높이는 0~4 사이로 지정하세요."
			if key==VOID and index!=0:
				return "전장 밖의 높이는 0으로 지정하세요."
			var info = legend[key]
			var cover = int(info.get("screen",0))
			var live = key!=VOID
			var slot = x+y*size.x
			mask[slot] = int(live)
			active_count += int(live)
			levels[slot] = index
			ramps[slot] = int(info.get("ramp",false))
			screens[slot] = index+cover if live else BLOCK
			max_height = maxi(max_height,index)
			check_sight = check_sight or index>0 or cover>0 or not live
	if active_count<size.x*size.y:
		for y in size.y:
			for x in size.x:
				var v = Vector2i(x,y)
				if contains(v):
					_outline(v)
	return ""

# An exposed edge is a coastline, not a whole missing rectangle. Store its
# exact outline once so rendering, overlays and mouse picking agree.
func _outline(v):
	var dirs = [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
	var open = dirs.map(func(side):return not contains(v+side))
	if not true in open:
		return
	var polygon = PackedVector2Array()
	var edges = []
	for i in 4:
		var normal = Vector2(dirs[i])
		var tangent = Vector2(dirs[(i+1)%4])
		var corner = Vector2(0.5,0.5)+(normal-tangent)*0.5
		var left = open[i] and open[i-1]
		var right = open[i] and open[(i+1)%4]
		var line = PackedVector2Array()
		if left:
			line.append(corner+(tangent-normal)*0.091)
		var low = 0.28 if left else 0.0
		var high = 0.72 if right else 1.0
		line.append(corner+tangent*low)
		if open[i]:
			for j in range(1,9):
				var s = lerpf(low,high,j/9.0)
				var uneven = (v.x*11+v.y*19+i*7+j*3+j*j)%13
				var inward = 0.015+0.004*uneven
				line.append(corner+tangent*s-normal*inward)
			if right:
				line.append(corner+tangent*high)
				line.append(corner+tangent*0.909-normal*0.091)
			else:
				line.append(corner+tangent)
			edges.append([i,line])
			line.resize(line.size()-1)
		polygon.append_array(line)
	outlines[v] = {"points":polygon,"edges":edges}

func contains(v):
	return v.x>=0 and v.y>=0 and v.x<size.x and v.y<size.y and mask[v.x+v.y*size.x]!=0

func height(v):
	return levels[v.x+v.y*size.x] if contains(v) else 0

func top(v):
	return Vector2(v)-Vector2(0,height(v)*RISE)

func pick(local):
	var x = floori(local.x)
	var y = floori(local.y)
	# The southern tile is drawn last when the two surfaces overlap.
	for row in [y+1,y]:
		var v = Vector2i(x,row)
		if contains(v):
			var dy = local.y-top(v).y
			if dy>=0 and dy<1:
				if v in outlines and not Geometry2D.is_point_in_polygon(local-top(v),outlines[v].points):
					continue
				return v
	return Vector2i(-1,-1)

# A two-level change is a cliff in both directions. Ramps remove only the
# one-level climbing surcharge. Negative means this edge cannot be used.
func climb(a:int,b:int) -> int:
	var delta = levels[b]-levels[a]
	if absi(delta)>1:
		return -1
	return 1 if delta>0 and not ramps[b] else 0

func movement(a,b,base_cost):
	if base_cost<=0 or not contains(a) or not contains(b):
		return 0
	var extra = climb(a.x+a.y*size.x,b.x+b.y*size.x)
	return base_cost+extra if extra>=0 else 0

func _blocks(v,a,dir,span,low,delta):
	var projected = (v.x-a.x)*dir.x+(v.y-a.y)*dir.y
	var obstruction = screens[v.x+v.y*size.x]
	# The line connects eye heights 3/4 of a level over each endpoint.
	return (4*(obstruction-low)-3)*span >= 4*delta*projected

func clear_line(a:Vector2i,b:Vector2i) -> bool:
	return first_blocker(a,b)==null

# Return the obstructing cell itself so the tactical view can explain the rule.
func first_blocker(a:Vector2i,b:Vector2i):
	if not contains(a):
		return a
	if not contains(b):
		return b
	if not check_sight or a==b:
		return null
	var dir = b-a
	var span = dir.length_squared()
	var low = levels[a.y*size.x+a.x]
	var delta = levels[b.y*size.x+b.x]-low
	var nx = absi(dir.x)
	var ny = absi(dir.y)
	var sx = Vector2i(signi(dir.x),0)
	var sy = Vector2i(0,signi(dir.y))
	var ix = 0
	var iy = 0
	var v = a
	while v!=b:
		var step = (1+2*ix)*ny-(1+2*iy)*nx
		# Passing exactly through a corner is legal if one side is open.
		if step==0 and _blocks(v+sx,a,dir,span,low,delta) and _blocks(v+sy,a,dir,span,low,delta):
			return v+sx if contains(v+sx) else v+sy
		if step<=0:
			v+=sx
			ix+=1
		if step>=0:
			v+=sy
			iy+=1
		if v!=b and _blocks(v,a,dir,span,low,delta):
			return v
	return null

func in_range(a,b,radius,bonus=true,pattern="diamond"):
	if radius==null or not contains(a) or not contains(b):
		return false
	var dx = absi(a.x-b.x)
	var dy = absi(a.y-b.y)
	var distance = dx+dy
	if pattern == "line":
		if dx != 0 and dy != 0:
			return false
	elif pattern == "surround":
		distance = maxi(dx, dy)
	var dz = levels[a.x+a.y*size.x]-levels[b.x+b.y*size.x]
	if radius[1]<=1 and absi(dz)>1:
		return false
	var reach = int(radius[1])+int(bonus and radius[1]>1 and dz>0)
	return distance>=radius[0] and distance<=reach and clear_line(a,b)

func height_bonus(a,b):
	return 2*signi(height(a)-height(b))
