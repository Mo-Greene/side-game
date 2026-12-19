extends RefCounted

# Local sprite coordinates are in a 78-pixel tile. Drawing the equipment as a
# separate layer lets the hands aim at the actual target, including diagonals.
const DARK = Color("2b2021")
const WOOD = Color("aa6537")
const LIGHT = Color("fff4c7")
const GOLD = Color("f6be58")
const MINT = Color("a6ffdb")
const SCARLET = Color("e24931")

static func _stroke(c,a,z,color,width=3.0):
	c.draw_line(a,z,DARK,width+2)
	c.draw_line(a,z,color,width)

static func _arrow(c,tip,dir,length):
	var side = dir.orthogonal()
	var tail = tip-length*dir
	_stroke(c,tail,tip,WOOD,2.3)
	c.draw_colored_polygon(PackedVector2Array([tip+dir*3,tip-dir*7+side*4,tip-dir*6-side*4]),DARK)
	c.draw_colored_polygon(PackedVector2Array([tip+dir*2,tip-dir*6+side*2.7,tip-dir*5-side*2.7]),LIGHT)
	for sign_ in [-1,1]:
		c.draw_line(tail+dir*7,tail+side*3*sign_,LIGHT,2)

static func equipment(c,center,frame,ex,flip):
	var scale = c.cell/78.0
	var dir = frame.dir
	if dir.is_zero_approx():
		dir = Vector2.LEFT if flip else Vector2.RIGHT
	var draw = frame.wind
	var power = frame.power
	var hand = Vector2(5*(-1 if flip else 1),-6 if ex.style=="horse" else 3)
	var angle = dir.angle()
	if ex.style=="heal":
		angle = -PI/2.0+(-1.0 if flip else 1.0)*(0.65-0.52*draw)
	elif ex.style=="bow":
		angle -= 0.16*signf(dir.x)
	else:
		angle -= (1-draw)*0.9*(-1 if flip else 1)
	c.draw_set_transform(center,0,Vector2.ONE*scale)
	var forward = Vector2.RIGHT.rotated(angle)
	var wrist = hand+forward*(7+power*8 if ex.style!="bow" else 11+draw*3)
	_stroke(c,hand,wrist,Color("d79861"),5)
	c.draw_set_transform(center+wrist*scale,angle,Vector2.ONE*scale)
	if ex.style=="bow":
		var curve = PackedVector2Array([Vector2(-10,-19),Vector2(-2,-12),Vector2(1,0),Vector2(-2,12),Vector2(-10,19)])
		c.draw_polyline(curve,DARK,5)
		c.draw_polyline(curve,GOLD,2.5)
		var draw_pos = Vector2(-10-draw*11*(1-clampf(power*9,0,1)),0)
		c.draw_polyline(PackedVector2Array([curve[0],draw_pos,curve[4]]),LIGHT,1.5)
		if c.motion.elapsed<ex.release:
			_arrow(c,draw_pos+Vector2(29,0),Vector2.RIGHT,28)
			c.draw_circle(draw_pos,3,Color("ffdaa0"))
	elif ex.style=="heal":
		_stroke(c,Vector2(-13,0),Vector2(15,0),WOOD)
		c.draw_circle(Vector2(16,0),7,DARK)
		c.draw_circle(Vector2(16,0),5,GOLD)
		c.draw_circle(Vector2(16,0),3,MINT)
		c.draw_arc(Vector2(16,0),5+draw*8,0,TAU,20,Color(MINT,draw*0.8),2)
	elif ex.style=="medic":
		_stroke(c,Vector2(-14,0),Vector2(28,0),WOOD)
		c.draw_circle(Vector2(29,0),6,DARK)
		c.draw_circle(Vector2(29,0),4,MINT)
	else:
		var tip = 30.0 if ex.style=="horse" else 35.0
		_stroke(c,Vector2(-19,0),Vector2(tip-7,0),WOOD)
		c.draw_line(Vector2(-12,-1),Vector2(tip-9,-1),GOLD,1.5)
		c.draw_colored_polygon(PackedVector2Array([Vector2(tip,0),Vector2(tip-12,5),Vector2(tip-9,0),Vector2(tip-12,-5)]),DARK)
		c.draw_colored_polygon(PackedVector2Array([Vector2(tip-1,0),Vector2(tip-10,3),Vector2(tip-8,-3)]),LIGHT)
		c.draw_line(Vector2(tip-13,-3),Vector2(tip-13,4),SCARLET,4)
		c.draw_line(Vector2(tip-13,2),Vector2(tip-23,4+power*5),SCARLET,3)
		if power>0.25:
			for edge in [-1,1]:
				var y = edge*7
				c.draw_line(Vector2(0,y),Vector2(tip-1,y*0.56),Color(LIGHT,power*0.8),2)
	c.draw_rect(Rect2(-4,-4,8,8),DARK)
	c.draw_rect(Rect2(-3,-3,6,6),Color("ffdaa0"))
	c.draw_set_transform(Vector2.ZERO)

static func dust(c,base,dir,phase,kind):
	var scale = c.cell/78.0
	var n = 5 if kind=="horse" else 3
	for i in n:
		var t = fposmod(phase+i*0.36,1)
		var p = base+scale*(Vector2((i%3-1)*7,16-t*8)-dir*(12+t*22))
		var w = scale*(2+4*t)
		c.draw_rect(Rect2(p,Vector2(1.45,1)*w),Color(Color("ffe7ac"),(1-t)*0.72))

static func projectile(c,ex,hit,elapsed):
	var u = clampf((elapsed-ex.release)/(ex.impact-ex.release),0,1)
	var a = c.point(ex.from)-Vector2(0,c.cell*0.076)
	var b = c.point(c.motion.units[hit.target].pos)-Vector2(0,c.cell*0.07)
	var dir = (b-a).normalized()
	var scale = c.cell/78.0
	a += dir*0.32*c.cell
	var h = minf(0.67*c.cell,0.21*a.distance_to(b))
	if ex.style == "cart":
		h = minf(1.45*c.cell, 0.48*a.distance_to(b))
	var p = a.lerp(b,u)-Vector2(0,4*u*(1-u)*h)
	var tangent = (b-a-Vector2(0,4*(1-2*u)*h)).normalized()
	if ex.style=="bow":
		c.draw_set_transform(p,0,Vector2.ONE*scale)
		c.draw_line(-tangent*50,-tangent*12,Color("fff1b8ac"),2.5)
		_arrow(c,Vector2.ZERO,tangent,29)
		c.draw_set_transform(Vector2.ZERO)
	elif ex.style=="cart":
		# Burning catapult boulder with smoke & fire trail
		c.draw_line(p - tangent * 36 * scale, p, Color("66554490"), 9 * scale)
		c.draw_line(p - tangent * 20 * scale, p, Color("ff7828cc"), 6 * scale)
		c.draw_circle(p, 10 * scale, DARK)
		c.draw_circle(p, 8 * scale, Color("6b6054"))
		c.draw_circle(p - tangent * 3 * scale, 5 * scale, GOLD)
	elif ex.style=="heal":
		c.draw_circle(p,10*scale,Color("71ffb366"))
		c.draw_circle(p,5*scale,MINT)
		c.draw_circle(p,2*scale,LIGHT)
	elif c.motion.command=="skill" or a.distance_to(b)>c.cell:
		c.draw_line(p-dir*c.cell*0.54,p,Color("ffe7abcc"),4*scale)
		c.draw_circle(p,5*scale,LIGHT)

static func impact(c,event,t):
	var center = c.point(event.pos)
	var heal = event.hit.amount>0
	var scale = c.cell/78.0
	var age = clampf(t/(0.43 if heal else 0.26),0,1)
	if age>=1:
		return
	c.draw_set_transform(center,0,Vector2.ONE*scale)
	if heal:
		c.draw_arc(Vector2(0,5),11+age*22,0,TAU,32,Color(MINT,1-age),3)
		for i in 5:
			var p = Vector2((i-2)*11,18-age*51-(i*7)%19)
			var col = Color(MINT,1-age)
			c.draw_line(p-Vector2(0,5),p+Vector2(0,5),col,3)
			c.draw_line(p-Vector2(5,0),p+Vector2(5,0),col,3)
	else:
		var ease = 1-pow(1-age,3)
		if age<0.46:
			c.draw_circle(Vector2.ZERO,17*(1-age*2),Color("fff5d8ce"))
		for i in 9:
			var dir = Vector2.RIGHT.rotated(i*TAU/9+0.25)
			var radius = (26+(i*13)%21)*ease
			var start = dir*maxf(0,radius-25*(1-age))
			var color = Color(LIGHT if i%2 else GOLD,1-age*age)
			c.draw_line(start,dir*radius,Color(SCARLET,0.72*(1-age)),6)
			c.draw_line(start,dir*radius,color,2.6)
	c.draw_set_transform(Vector2.ZERO)

static func action(c):
	var m = c.motion
	var ex = m.active
	if ex!=null and m.elapsed>=ex.release and m.elapsed<ex.impact:
		for hit in ex.hits:
			projectile(c,ex,hit,m.elapsed)
	if m.command=="event" and not m.walking():
		var u = (m.elapsed-m.walk)/(m.duration-m.walk)
		var center = c.point(m.path.back())
		c.draw_arc(center,c.cell*(0.1+0.6*u),0,TAU,36,Color(GOLD,1-u),4)
		for i in 7:
			var pos = center+Vector2((i-3)*0.085,-u*0.92-float(i%3)/7)*c.cell
			c.diamond(pos,5.0,Color(LIGHT,1-u))
	for id in m.impacts:
		var event = m.impacts[id]
		impact(c,event,m.elapsed-event.time)

static func weather_fx(c):
	if c.b == null or not c.pack.rules().get("weather", false):
		return
	var w = c.b.state.weather
	if w == "sunny":
		return
	var win: Rect2 = c.MAP_WINDOW
	if w == "cloudy":
		c.draw_rect(win, Color("14171c22"))
		return
	var t = c.clock_time
	var is_storm = (w == "storm")
	c.draw_rect(win, Color("0d161f2c" if is_storm else "101a2420"))
	var drops = 68 if is_storm else 46
	var dx = -24.0 if is_storm else -11.0
	var dy = 42.0 if is_storm else 32.0
	var col = Color("b8d4e852" if is_storm else "a6c8de42")
	for i in drops:
		var sx = fposmod(float(i * 97 + (i % 7) * 23) + t * (-260.0 if is_storm else -110.0), win.size.x)
		var sy = fposmod(float(i * 61 + (i % 5) * 41) + t * (540.0 if is_storm else 380.0), win.size.y)
		var a = win.position + Vector2(sx, sy)
		var z = a + Vector2(dx, dy)
		if win.has_point(z):
			c.draw_line(a, z, col, 1.4 if is_storm else 1.1)
	if is_storm:
		for k in 7:
			var wy = win.position.y + 60.0 + k * 105.0
			var wx = win.position.x + fposmod(float(k * 211) - t * 420.0, win.size.x)
			c.draw_line(Vector2(wx, wy), Vector2(wx + 115.0, wy - 14.0), Color("d4e2eb28"), 2.0)
