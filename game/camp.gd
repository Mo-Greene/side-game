extends "res://game/canvas.gd"

var camp_id = ""
var reposition = false
var roster_page = 0

func camp_reset():
	reposition = false
	roster_page = 0
	camp_id = pack.loadout.order.front() if not pack.loadout.order.is_empty() else ""

func camp_edit(key):
	var data = pack.loadout.duplicate(true)
	var order = data.order
	if key=="arrange":
		reposition = not reposition
		return true
	if key=="roster":
		roster_page = (roster_page+1)%ceili(order.size()/5.0)
		return true
	if key.begins_with("officer:"):
		var other = key.trim_prefix("officer:")
		if not reposition:
			camp_id = other
			return true
		var first = order.find(camp_id)
		var second = order.find(other)
		order[first] = other
		order[second] = camp_id
		reposition = false
	elif key.begins_with("gear:"):
		var item = key.trim_prefix("gear:")
		var old = data.gear.find_key(item)
		if old != null:
			data.gear.erase(old)
		if old != camp_id:
			data.gear[camp_id] = item
	elif key.begins_with("job:"):
		var job = key.trim_prefix("job:")
		if data.jobs.get(camp_id)==job:
			data.jobs.erase(camp_id)
		else:
			data.jobs[camp_id] = job
	else:
		return false
	var revised = pack.instance(pack.battle.id,data)
	if revised == null:
		return false
	pack = revised
	b = Battle.new(pack)
	return true

func camp_message():
	if pack.battle.has("reinforcement"):
		return "봉화에 응답한 담소가 합류했습니다. 동문 H5가 열렸습니다." if pack.loadout.flags.get("beacon_lit",false) else "봉화가 꺼졌습니다. 동문이 닫혀 북쪽과 남쪽으로 우회해야 합니다."
	if pack.battle.win.get("type")=="choice":
		var guide = "담소와 함께 성에 도착했습니다." if pack.loadout.flags.get("beacon_lit",false) else "길잡이 담소가 합류했습니다."
		return guide+("   두 창고 보존 · 회복약 1개" if b.potions else "   창고 한 곳 보존 · 추가 약재 없음")
	return pack.data.title

func draw_camp():
	box(0,0,1440,900,Color("0a1517ec"))
	box(120,66,1200,768,INK,GOLD)
	box(129,75,1182,750,Color.TRANSPARENT,EDGE)
	txt("군영",169,139,40,GOLD,135,0,title)
	txt(pack.battle.name,302,136,30,PAPER,488,0,bold)
	txt("부대 레벨  %02d"%pack.level,973,135,23,JADE,245,2,bold)
	box(166,164,1105,1,EDGE)
	txt(camp_message(),168,205,21,PAPER,1100)
	txt("교대할 장수를 선택하세요" if reposition else "출진 명단    /    배치 위치",169,259,20,GOLD,365,0,bold)
	var data = pack.loadout
	for i in range(roster_page*5,mini(data.order.size(),roster_page*5+5)):
		var id = data.order[i]
		var y = 278+i%5*79
		button("officer:"+id,"",168,y,342,70,id==camp_id)
		portrait(id,Rect2(176,y+5,60,60))
		var color = INK if id==camp_id else PAPER
		txt(b.name_of(id),248,y+43,22,color,110,0,bold)
		txt(NAMES.get(pack.kind(id),pack.kind(id)),358,y+42,18,color,82)
		txt(pack.battle.allies[id],440,y+43,20,color,62,1,bold)
	if data.order.size()>5:
		button("roster","다음 명단",168,678,145)
	if camp_id!="":
		button("arrange","교대 취소" if reposition else "배치 교대",326,678,184,42,reposition)
		var id = camp_id
		var s = pack.stats(id)
		var skill = Battle.SKILLS.get(pack.kind(id))
		box(556,249,180,180,Color("263f3c"),EDGE)
		portrait(id,Rect2(558,251,176,176))
		txt(b.name_of(id),764,285,32,PAPER,270,0,bold)
		var job = Pack.JOBS.get(data.jobs.get(id),["기본"])[0]
		txt(job+"  ·  "+NAMES.get(pack.kind(id),pack.kind(id)),1048,280,20,GOLD,213,2)
		txt("체력 %d    공격 %d    방어 %d    이동 %d"%[s.hp,s.atk,s.def,s.move],764,339,20,PAPER,500)
		if skill:
			txt("책략  ·  "+skill[0]+"   /   전투당 1회",764,383,19,JADE,490)
			txt("거리 %d 이내 %s %d"%[skill[1],"적 전체 피해" if skill[2]<0 else "아군 장수 회복",abs(skill[2])],764,416,18,MUTED,490)
		txt("장신구     하나만 착용 · 다시 누르면 해제",556,477,19,GOLD,694,0,bold)
		var i = 0
		for item in Pack.ITEMS:
			var owner = data.gear.find_key(item)
			var entry = Pack.ITEMS[item]
			var x = 556+i*241
			button("gear:"+item,entry[0],x,495,222,48,owner==id,item=="seal" and pack.level<3)
			var effect_name = {"move":"이동","def":"방어","atk":"공격"}[entry[1]]
			var current = b.name_of(owner) if owner!=null else "미착용"
			txt("%s +%d  ·  %s"%[effect_name,entry[2],"3레벨 해금" if item=="seal" and pack.level<3 else current],x,574,17,MUTED,222,1)
			i += 1
		txt("전직     3레벨부터 군영에서 변경 가능",556,624,19,GOLD,710,0,bold)
		button("job:offense","선봉  ·  공격 +2",556,645,229,48,job=="선봉",pack.level<3)
		button("job:defense","수비  ·  방어 +2",797,645,229,48,job=="수비",pack.level<3)
	box(166,739,1105,1,EDGE)
	button("menu","메뉴",169,756,156,50)
	txt("출진 전 장비와 배치는 자동으로 저장됩니다.",350,790,19,MUTED,609)
	button("deploy","출진   ›",1040,756,229,50,true)
