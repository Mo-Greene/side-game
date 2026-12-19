extends RefCounted

# Slide-in illustration cut-in banner for crits, signature skills, duels, and debates.
var queue = []
var current = null
var elapsed = 0.0
var duration = 1.15

func trigger(items: Array):
	for item in items:
		queue.append(item)
	if current == null and not queue.is_empty():
		_next()

func _next():
	if queue.is_empty():
		current = null
		elapsed = 0.0
		return
	current = queue.pop_front()
	elapsed = 0.0

func active() -> bool:
	return current != null

func advance(dt: float):
	if current == null:
		return
	elapsed += dt
	if elapsed >= duration:
		_next()

func skip():
	_next()

func clear():
	queue.clear()
	current = null
	elapsed = 0.0

func draw(host):
	if current == null:
		return
	var t = clampf(elapsed / duration, 0.0, 1.0)
	var enter = smoothstep(0.0, 0.16, t)
	var leave = 1.0 - smoothstep(0.84, 1.0, t)
	var alpha = enter * leave
	var slide = (1.0 - enter) * 180.0 - (1.0 - leave) * 120.0
	var y = 290.0
	var h = 216.0
	host.box(0, 0, 1440, 900, Color(0.04, 0.02, 0.02, 0.48 * alpha))
	host.box(0, y, 1440, h, Color(0.13, 0.07, 0.06, 0.96 * alpha))
	host.box(0, y, 1440, 3, Color(host.GOLD, alpha))
	host.box(0, y + 6, 1440, 1, Color(host.BRONZE, alpha))
	host.box(0, y + h - 7, 1440, 1, Color(host.BRONZE, alpha))
	host.box(0, y + h - 3, 1440, 3, Color(host.GOLD, alpha))
	var actor = str(current.get("actor", ""))
	var tag = str(current.get("tag", ""))
	var line = str(current.get("line", ""))
	var pic_x = 135.0 + slide
	var pic_rect = Rect2(pic_x, y - 24, 240, 260)
	host.box(pic_rect.position.x - 3, pic_rect.position.y - 3, pic_rect.size.x + 6, pic_rect.size.y + 6, Color(host.INK, alpha), Color(host.GOLD, alpha))
	var tex = host.pack.cutin(actor, tag) if host.pack != null else null
	if tex != null:
		var wh = tex.get_size()
		var sf = minf(wh.x / pic_rect.size.x, wh.y / pic_rect.size.y)
		var crop = pic_rect.size * sf
		host.draw_texture_rect_region(tex, pic_rect, Rect2((wh - crop) / 2.0, crop), Color(1, 1, 1, alpha))
	elif actor in host.pack.data.actors:
		host.portrait(actor, pic_rect, tag)
	var tag_names = {"crit": "필살 일격", "skill": "책략 발동", "counter": "선제 반격", "smug": "패도 일갈", "noble": "왕도 일갈", "duel": "일기토"}
	var badge = tag_names.get(tag, "결전")
	var name_str = host.b.name_of(actor) if host.b != null and actor in host.pack.data.actors else actor
	host.txt(badge, 420.0 + slide * 0.4, y + 58, 22, Color(host.GOLD, alpha), 320, 0, host.title)
	host.txt(name_str, 420.0 + slide * 0.4, y + 108, 44, Color(host.PAPER, alpha), 480, 0, host.title)
	host.txt("“" + line + "”", 420.0 + slide * 0.4, y + 168, 26, Color("f6dfaa", alpha), 920, 0, host.title)
	host.txt("Space · 건너뛰기", 1180, y + h - 18, 16, Color(host.MUTED, alpha), 220, 2)
