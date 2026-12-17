extends Control

# The draft always belongs to a new pack. Source files are read-only here.
signal closed(saved_id)
const Pack = preload("res://game/pack.gd")
const GOLD = Color("ebc276")
const JADE = Color("94e2c5")
const INK = Color("13272a")
var host
var data
var draft_id
var stage
var person
var active_lines
var stage_select = OptionButton.new()
var terrain_select = OptionButton.new()
var height_select = OptionButton.new()
var field_preview = preload("res://game/landscape.gd").new()
var preview_button
var dragging = false
var last_brush = Pack.INVALID
var actor_select = OptionButton.new()
var class_select = OptionButton.new()
var ai_select = OptionButton.new()
var mode = OptionButton.new()
var dialogue_select = OptionButton.new()
var line_select = OptionButton.new()
var speaker = OptionButton.new()
var words = TextEdit.new()
var turn_limit = SpinBox.new()
var map_width = SpinBox.new()
var map_rows = SpinBox.new()
var actor_name = LineEdit.new()
var pack_name = LineEdit.new()
var stage_name = LineEdit.new()
var hint = Label.new()
var preview = TextureRect.new()
var file = FileDialog.new()
var custom_images = {}
var original
var positions = {}
var undo = []
var origin = Vector2(50,176)
var cell = 62.0
var discard = ConfirmationDialog.new()

func _style(color):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_border_width_all(1)
	style.border_color = Color("546760")
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style

func _put(node,x,y,w,h):
	add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	return node

func _label(text,x,y,w):
	var label = _put(Label.new(),x,y,w,32)
	label.text = text
	label.add_theme_color_override("font_color",GOLD)
	return label

func _button(text,x,y,w,callback,prime=false):
	var btn = _put(Button.new(),x,y,w,40)
	btn.text = text
	btn.pressed.connect(callback)
	if prime:
		btn.add_theme_stylebox_override("normal",_style(Color("95632d")))
	return btn

func _list(node,items,index=0):
	node.clear()
	for item in items:
		node.add_item(str(item))
	if not items.is_empty():
		node.select(clampi(index,0,items.size()-1))

func _say(text,bad=false):
	hint.add_theme_color_override("font_color",Color("ff9c7d") if bad else JADE)
	hint.text = text

func setup(game):
	host = game
	original = host.pack
	data = original.data.duplicate(true)
	var palette = JSON.parse_string(FileAccess.get_file_as_string(host.archive.BUNDLED))
	if palette is Dictionary and palette.get("terrain") is Dictionary:
		for token in palette.terrain:
			if token not in data.terrain:
				var entry = palette.terrain[token].duplicate(true)
				for key in ["costByClass","atkByClass"]:
					for unit_kind in entry.get(key,{}).keys():
						if not unit_kind in data.classes:
							entry[key].erase(unit_kind)
				data.terrain[token] = entry
	var n = 1
	while DirAccess.dir_exists_absolute(host.archive.root.path_join("custom_%02d"%n)):
		n+=1
	draft_id = "custom_%02d"%n
	data.id = draft_id
	data.title += " 외전"
	size = Vector2(1440,900)
	theme = Theme.new()
	theme.default_font = host.face
	theme.default_font_size = 18
	for cls in ["Button","OptionButton","LineEdit","TextEdit"]:
		theme.set_stylebox("normal",cls,_style(Color("264345") if cls in ["Button","OptionButton"] else Color("0e2022")))
		theme.set_stylebox("hover",cls,_style(Color("3c5c57")))
	_label("시나리오 공방   /   "+draft_id,35,26,335)
	_put(pack_name,373,21,422,42)
	pack_name.text = data.title
	pack_name.text_changed.connect(func(s):data.title=s)
	_button("검사",742,22,94,validate_draft)
	_button("새 팩으로 저장",846,22,175,save_copy,true)
	_button("저장 후 시험",1031,22,165,save_and_test)
	_button("닫기",1206,22,187,func():discard.popup_centered())
	add_child(discard)
	discard.dialog_text = "저장하지 않은 편집 내용을 버리고 돌아갈까요?"
	discard.ok_button_text = "편집 종료"
	discard.cancel_button_text = "계속 편집"
	discard.confirmed.connect(func():closed.emit(""))
	_put(stage_select,36,93,254,43)
	_list(stage_select,data.battles.map(func(level):return level.name))
	stage_select.item_selected.connect(switch_stage)
	_put(stage_name,302,93,324,43)
	stage_name.text_changed.connect(func(s):
		stage.name=s
		stage_select.set_item_text(stage_select.selected,s))
	_label("턴",642,99,37)
	_put(turn_limit,677,93,128,43)
	turn_limit.min_value=1
	turn_limit.max_value=9999
	turn_limit.value_changed.connect(func(v):stage.limit=int(v))
	_put(mode,36,771,186,43)
	_list(mode,["지형 칠하기","장수 배치","칸 정보","높이 지정"])
	mode.item_selected.connect(tool_changed)
	_put(terrain_select,234,771,212,43)
	_list(terrain_select,data.terrain.keys().map(func(k):return k+"   "+data.terrain[k].name))
	_put(height_select,234,771,212,43)
	_list(height_select,["0   저지대","1   완만한 언덕","2   고지대","3   능선","4   정상"])
	height_select.hide()
	_button("지도 실행 취소",458,772,170,undo_map)
	preview_button = _button("입체 보기",640,772,165,toggle_preview)
	field_preview.embedded=true
	field_preview.hide()
	add_child(field_preview)
	_label("장수 명부   /   모든 전투에 공통 적용",850,97,538)
	_put(actor_select,850,140,543,42)
	actor_select.item_selected.connect(func(i):switch_person(data.actors.keys()[i]))
	_put(preview,850,197,138,138)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_put(actor_name,1006,197,217,40)
	actor_name.text_changed.connect(func(s):
		data.actors[person].name=s
		actor_select.set_item_text(actor_select.selected,s+"   /   "+person)
		speaker.set_item_text(actor_select.selected,s)
		queue_redraw())
	_put(class_select,1234,197,159,40)
	_list(class_select,data.classes.keys().map(func(k):return host.NAMES.get(k,k)))
	class_select.item_selected.connect(func(i):
		data.actors[person]["class"]=data.classes.keys()[i]
		refresh_portrait())
	_button("초상 불러오기",1006,246,185,func():file.popup_centered_ratio(0.78))
	_button("초상 비우기",1201,246,192,func():
		custom_images[person]=null
		refresh_portrait())
	_button("이 장수 배치",1006,295,126,func():
		mode.select(1)
		tool_changed(1)
		_say("출발할 칸을 누르세요. 전장에 없던 장수는 아군으로 추가됩니다."))
	_button("장수 추가",1140,295,112,add_officer)
	_put(ai_select,1260,295,133,40)
	_list(ai_select,["고정","추격","약탈","경계","지원","유격"])
	ai_select.item_selected.connect(func(i):
		if stage == null:
			return
		var ai_keys = Pack.AI_TYPES
		for e in stage.enemies:
			if e.actor == person:
				e.ai = ai_keys[i]
				_say("%s AI → %s"%[data.actors[person].name, ai_select.get_item_text(i)])
				return)
	add_child(file)
	file.access=FileDialog.ACCESS_FILESYSTEM
	file.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	file.title="장수 초상 선택"
	file.filters=PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; PNG, JPG, WebP"])
	file.file_selected.connect(import_portrait)
	_label("대화 편집",850,369,535)
	_put(dialogue_select,850,413,543,42)
	dialogue_select.item_selected.connect(switch_dialogue)
	_put(line_select,850,472,150,42)
	line_select.item_selected.connect(switch_line)
	_put(speaker,1010,472,383,42)
	speaker.item_selected.connect(func(i):
		if line_select.selected>=0:
			active_lines[line_select.selected][0]=data.actors.keys()[i])
	_put(words,850,530,543,168)
	words.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	words.text_changed.connect(func():
		if line_select.selected>=0:
			active_lines[line_select.selected][1]=words.text)
	_button("대사 추가",850,711,263,func():
		active_lines.append([person,"새 대사"])
		refresh_lines(active_lines.size()-1))
	_button("대사 삭제",1124,711,269,func():
		if not active_lines.is_empty():
			active_lines.remove_at(line_select.selected)
			refresh_lines(0))
	_label("가로",850,777,49)
	_put(map_width,905,771,112,43)
	_label("세로",1035,777,49)
	_put(map_rows,1090,771,112,43)
	for control in [map_width,map_rows]:
		control.min_value=1
		control.max_value=26 if control==map_width else 50
	_button("크기 적용",1221,772,172,resize_map)
	_put(hint,36,842,1370,43)
	hint.clip_text=true
	refresh_actors()
	var idx = data.battles.map(func(level):return level.id).find(original.battle.id)
	stage_select.select(idx)
	switch_stage(idx)
	_say("드래그로 지형을 칠합니다. 전장 바깥으로 윤곽을 깎거나, 높이 지정으로 언덕과 절벽을 만드세요.")

func refresh_actors():
	var ids=data.actors.keys()
	_list(actor_select,ids.map(func(id):return data.actors[id].name+"   /   "+id))
	_list(speaker,ids.map(func(id):return data.actors[id].name))
	switch_person(ids[0])

func switch_person(id):
	person = id
	actor_select.select(data.actors.keys().find(id))
	actor_name.text=data.actors[id].name
	class_select.select(data.classes.keys().find(data.actors[id]["class"]))
	ai_select.disabled = true
	if stage != null:
		for e in stage.enemies:
			if e.actor == id:
				ai_select.disabled = false
				var ai_idx = Pack.AI_TYPES.find(str(e.get("ai","hold")))
				if ai_idx >= 0:
					ai_select.select(ai_idx)
				break
	refresh_portrait()
	queue_redraw()

func refresh_portrait():
	preview.texture = custom_images[person] if person in custom_images else original.portrait(person)
	if not preview.texture:
		var kind = data.actors[person]["class"]
		preview.texture=host.sprites["a"+(kind if kind in host.NAMES else "spear")+"idle"]

func import_portrait(path):
	var handle=FileAccess.open(path,FileAccess.READ)
	if not handle or handle.get_length()>16777216 or not path.get_extension().to_lower() in ["png","jpg","jpeg","webp"]:
		_say("16MB 이하 PNG, JPG, WebP를 선택하세요.",true)
		return
	var image=Image.new()
	if image.load(path)!=OK or image.is_empty():
		_say("그림을 읽을 수 없습니다.",true)
		return
	custom_images[person]=ImageTexture.create_from_image(image)
	refresh_portrait()
	_say("초상을 적용했습니다. 새 팩에 저장하면 대화와 군영에도 표시됩니다.")

func add_officer():
	var n=1
	while data.actors.has("guest"+str(n)):
		n+=1
	var id="guest"+str(n)
	data.actors[id]={"name":"신장수 "+str(n),"class":data.classes.keys().front()}
	refresh_actors()
	switch_person(id)
	switch_line(line_select.selected)
	mode.select(1)
	tool_changed(1)
	_say("이름과 병종을 정하고 지도에서 빈 칸을 눌러 배치하세요.")

func switch_stage(i):
	close_preview()
	stage=data.battles[i]
	if not stage.has("heights"):
		stage.heights=stage.map.map(func(row):return "0".repeat(row.length()))
	stage_name.text=stage.name
	turn_limit.value=stage.limit
	layout_map()
	var options=["출진 대화"]
	for o in stage.outros:
		options.append("결과  /  "+str(o.get("ifFlag","기본")))
	_list(dialogue_select,options)
	switch_dialogue(0)
	undo.clear()
	reindex()

func layout_map():
	map_width.value=stage.map[0].length()
	map_rows.value=stage.map.size()
	cell=minf(742.0/map_width.value,564.0/map_rows.value)
	origin=Vector2(435,461)-Vector2(map_width.value,map_rows.value)*cell/2

func map_anchors():
	# Cropping may remove terrain, but must never silently remove a script target.
	var anchors=positions.keys()+stage.win.get("stores",[])
	for key in ["at","exit"]:
		if stage.win.has(key):
			anchors.append(stage.win[key])
	if stage.has("reinforcement"):
		anchors.append_array([stage.reinforcement.at,stage.reinforcement.open])
	for wave in stage.get("waves",[]):
		anchors.append(wave.at)
	for event in stage.events:
		anchors.append(event.at)
		for effect in event.effects:
			if effect.op=="reinforce":
				anchors.append(effect.at)
				anchors.append_array(effect.get("fallback",[]))
	return anchors

func resize_map():
	var w=int(map_width.value)
	var h=int(map_rows.value)
	if w==stage.map[0].length() and h==stage.map.size():
		return
	for at in map_anchors():
		var v=Pack.coord(at)
		if v.x>=w or v.y>=h:
			_say("%s에 배치 또는 목표가 있습니다. 해당 칸을 포함해 주세요."%at,true)
			return
	close_preview()
	remember_map()
	for y in h:
		if y>=stage.map.size():
			stage.map.append(Pack.Field.VOID.repeat(w))
			stage.heights.append("0".repeat(w))
		else:
			stage.map[y]=stage.map[y].left(w).rpad(w,Pack.Field.VOID)
			stage.heights[y]=stage.heights[y].left(w).rpad(w,"0")
	stage.map.resize(h)
	stage.heights.resize(h)
	layout_map()
	queue_redraw()
	_say("%d × %d 적용   ·   늘어난 영역에 지형을 칠하세요. 지도 실행 취소로 이전 크기와 지형을 복구할 수 있습니다."%[w,h])

func switch_dialogue(i):
	active_lines=stage.intro if i==0 else stage.outros[i-1].lines
	refresh_lines(0)

func refresh_lines(i):
	_list(line_select,range(1,active_lines.size()+1),i)
	switch_line(line_select.selected)

func switch_line(i):
	words.editable=i>=0
	speaker.disabled=i<0
	words.text=active_lines[i][1] if i>=0 else ""
	if i>=0:
		speaker.select(data.actors.keys().find(active_lines[i][0]))

func reindex():
	positions.clear()
	for id in stage.allies:
		positions[stage.allies[id]]=id
	for e in stage.enemies:
		positions[e.at]=e.actor
	queue_redraw()

func close_preview():
	field_preview.hide()
	preview_button.text="입체 보기"
	dragging=false
	queue_redraw()

func toggle_preview():
	if field_preview.visible:
		close_preview()
		_say("지도를 다시 편집할 수 있습니다.")
		return
	var design = Pack.new()
	design.battle=stage
	design.data=data
	design.field=Pack.Field.new()
	var reason=design.field.load_map(stage,data.terrain)
	if reason!="":
		_say(reason,true)
		return
	design.size=design.field.size
	var lift=design.field.max_height*Pack.Field.RISE
	var step=minf(725.0/design.size.x,539.0/(design.size.y+lift))
	var offset=Vector2(440,459)-Vector2(design.size.x,design.size.y-lift)*step*0.5
	field_preview.configure(design,offset,step,host.tiles,host.face)
	field_preview.show()
	preview_button.text="편집으로"
	_say("전투용 지형 미리보기   ·   %d칸   ·   최고 높이 %d   ·   장수와 목표 표시는 생략됩니다."%[design.field.active_count,design.field.max_height])
	queue_redraw()

func tool_changed(index):
	close_preview()
	height_select.visible=index==3
	terrain_select.visible=index!=3
	terrain_select.disabled=index!=0
	_say(["지형을 선택한 뒤 드래그하세요. 전장 바깥은 높이도 0으로 돌아갑니다.","장수를 고른 뒤 이동할 칸을 누르세요.","칸을 누르면 지형과 높이, 방어 정보를 확인합니다.","높이 차이가 2 이상이면 절벽입니다. 드래그 한 번을 한꺼번에 되돌릴 수 있습니다."][index])

func remember_map():
	undo.append([stage.map.duplicate(),stage.allies.duplicate(),stage.enemies.duplicate(true),stage.heights.duplicate()])
	if undo.size()>100:
		undo.pop_front()

func undo_map():
	close_preview()
	if undo.is_empty():
		return
	var entry = undo.pop_back()
	stage.map=entry[0]
	stage.allies=entry[1]
	stage.enemies=entry[2]
	stage.heights=entry[3]
	layout_map()
	reindex()
	_say("직전 지도 편집을 되돌렸습니다.")

func edit_tile(v,continuing=false):
	if field_preview.visible or v.x<0 or v.y<0 or v.y>=stage.map.size() or v.x>=stage.map[0].length():
		return
	var at=Pack.label(v)
	var token=stage.map[v.y][v.x]
	if mode.selected==2:
		if at in positions:
			switch_person(positions[at])
		var t=data.terrain[token]
		_say("%s   %s   높이 %s   %s   방어 +%d   %s"%[at,t.name,stage.heights[v.y][v.x],"통행 불가" if t.cost==null else "이동 %d"%t.cost,t.def,str(positions.get(at,""))])
		return
	if mode.selected==3 and token==Pack.Field.VOID:
		_say("전장 바깥은 지형을 먼저 칠하세요.",true)
		return
	if not continuing:
		remember_map()
	if mode.selected==0:
		stage.map[v.y][v.x]=data.terrain.keys()[terrain_select.selected]
		if stage.map[v.y][v.x]==Pack.Field.VOID:
			stage.heights[v.y][v.x]="0"
	elif mode.selected==3:
		stage.heights[v.y][v.x]=str(height_select.selected)
	else:
		if at in positions or stage.get("reinforcement",{}).get("actor")==person or stage.get("waves",[]).any(func(w):return w.actor==person):
			_say("이미 점유한 칸이거나 조건부 증원 장수입니다.",true)
			undo.pop_back()
			return
		var enemy=stage.enemies.filter(func(e):return e.actor==person)
		if enemy.is_empty():
			stage.allies[person]=at
		else:
			enemy[0].at=at
	reindex()
	_say("%s   %s   높이 %s   ·   변경됨"%[at,data.terrain[stage.map[v.y][v.x]].name,stage.heights[v.y][v.x]])
	return true

func _gui_input(event):
	if field_preview.visible:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=false
		if event.pressed:
			last_brush=Vector2i(((event.position-origin)/cell).floor())
			var changed=edit_tile(last_brush)
			dragging=mode.selected in [0,3] and changed==true
	elif event is InputEventMouseMotion and dragging:
		if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			dragging=false
			return
		var next=Vector2i(((event.position-origin)/cell).floor())
		if next==last_brush:
			return
		var span=next-last_brush
		var steps=maxi(absi(span.x),absi(span.y))
		for i in range(1,steps+1):
			edit_tile(last_brush+Vector2i((Vector2(span)*i/steps).round()),true)
		last_brush=next

func _draw():
	draw_rect(Rect2(0,0,1440,900),INK)
	draw_rect(Rect2(0,79,1440,1),GOLD)
	draw_rect(Rect2(825,90,1,725),Color("526b66"))
	if not stage or field_preview.visible:
		return
	for y in stage.map.size():
		for x in stage.map[y].length():
			var r=Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell)
			var key=stage.map[y][x]
			var at=Pack.label(Vector2i(x,y))
			var h=int(stage.heights[y][x])
			if key==Pack.Field.VOID:
				draw_rect(r,Color("233537"))
				draw_line(r.position,r.end,Color("324744"),1.0)
				draw_line(Vector2(r.end.x,r.position.y),Vector2(r.position.x,r.end.y),Color("324744"),1.0)
			else:
				draw_texture_rect(host.tiles.get(key+"0",host.tiles[".0"]),r,false)
				if key in ["#","G","C","B","^","g","m"]:
					draw_texture_rect(host.ground.scenery("C" if key=="B" else key,10 if key=="#" else 0),r,false)
				if key=="s":
					for line in 5:
						draw_line(r.position+Vector2(0.2,0.16+line*0.15)*cell,r.position+Vector2(0.8,0.16+line*0.15)*cell,INK,2)
				if h>0 or mode.selected==3:
					var color=[Color("5994be"),Color("73bd8c"),GOLD,Color("e8824e"),Color("da5443")][h]
					draw_rect(r,Color(color,0.28))
					var sz=minf(20,cell*0.48)
					draw_rect(Rect2(r.position,Vector2.ONE*sz),INK)
					draw_string(host.bold,r.position+Vector2(0,sz*0.79),str(h),1,sz,maxi(8,int(sz*0.8)),color)
			draw_rect(r,INK,false,1)
			if x==0:
				draw_string(host.face,Vector2(origin.x-34,r.get_center().y+5),str(y+1),1,30,mini(15,int(cell)),JADE)
			if y==0:
				draw_string(host.face,r.position-Vector2(0,7),String.chr(65+x),1,cell,16,JADE)
			if at in stage.win.get("stores",[]) or at in [stage.win.get("at"),stage.win.get("exit")] or stage.events.any(func(e):return e.at==at):
				draw_rect(r.grow(-2),GOLD,false,4)
			if not at in positions:
				continue
			var id=positions[at]
			var label_box=Rect2(r.position+Vector2(2,cell*0.36),Vector2(cell-4,cell*0.53))
			draw_rect(label_box,Color("1d4666") if stage.allies.has(id) else Color("933e33"))
			if person==id:
				draw_rect(r.grow(-2),JADE,false,3)
			draw_string(host.bold,Vector2(r.position.x,label_box.get_center().y+5),data.actors[id].name.left(3),1,cell,mini(16,int(cell/3)),Color.WHITE)

func validate_draft():
	var error=Pack.new().validate(data)
	_say("검사 통과  ·  "+draft_id if error=="" else error,error!="")
	return error==""

func save_copy(test_after = false):
	if not validate_draft():
		return
	var folder=host.archive.root.path_join(draft_id)
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder.path_join("portraits"))!=OK:
		_say("새 폴더를 만들 수 없습니다. 기존 팩은 덮어쓰지 않습니다.",true)
		return
	for id in data.actors:
		var tex=custom_images[id] if id in custom_images else original.portrait(id)
		if tex and tex.get_image().save_png(folder.path_join("portraits").path_join(id+".png"))!=OK:
			_say("초상 저장에 실패했습니다. "+id,true)
			return
	var path=folder.path_join("pack.json")
	var output=FileAccess.open(path,FileAccess.WRITE)
	if output==null:
		_say("팩 파일을 저장할 수 없습니다.",true)
		return
	output.store_string(JSON.stringify(data,"  ",false))
	output.close()
	if Pack.new().read(path)!="":
		_say("저장 검증에 실패했습니다.",true)
		return
	closed.emit(("test:" if test_after else "") + draft_id)

func save_and_test():
	save_copy(true)
