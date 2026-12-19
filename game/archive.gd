extends RefCounted

const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
const BUNDLED = "res://packs/river/pack.json"
const BUNDLED_PILOT = "res://packs/jojo_pilot/pack.json"
const LEGACY = "res://packs/river/legacy03.json"
var catalog = []
var root = ""
var save_prefix = ""

func _append_bundled(path: String, prefix: String):
	var p = Pack.new()
	if p.read(path) != "":
		return
	if catalog.any(func(entry): return entry.error == "" and entry.pack.digest == p.digest):
		return
	for level in p.data.battles:
		var inst = p.instance(level.id, {"order": [], "gear": {}, "jobs": {}, "flags": {}})
		catalog.append({"name": prefix + "  /  " + level.name, "error": "", "pack": inst, "start": p.data.start == level.id})

func scan():
	catalog.clear()
	if OS.has_feature("web"):
		root = "user://packs"
		_append_bundled(BUNDLED, "1장 · 비어 있는 군기")
		_append_bundled(BUNDLED_PILOT, "삼국지 침착전 · 복양")
		return
	root = ProjectSettings.globalize_path("res://packs") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("packs")
	var dir = DirAccess.open(root)
	if dir:
		var folders = Array(dir.get_directories())
		folders.sort_custom(func(a, b):
			if a == "river":
				return true
			if b == "river":
				return false
			return a < b)
		for folder in folders:
			var file = root.path_join(folder).path_join("pack.json")
			if not FileAccess.file_exists(file):
				continue
			var pack = Pack.new()
			var err = pack.read(file)
			if err == "" and pack.data.id != folder:
				err = "폴더명과 팩 ID가 다릅니다."
			if err != "":
				catalog.append({"name":folder,"error":err})
				continue
			for level in pack.data.battles:
				var instance = pack.instance(level.id,{"order":[],"gear":{},"jobs":{},"flags":{}})
				catalog.append({"name":folder+"   ·   "+pack.data.title+"  /  "+level.name,"error":"","pack":instance,"start":pack.data.start == level.id})
	_append_bundled(BUNDLED, "내장 원본")
	_append_bundled(BUNDLED_PILOT, "내장 · 삼국지 침착전")

func initial():
	for entry in catalog:
		if entry.error == "" and entry.start and entry.pack.data.id == "river":
			return entry.pack
	for entry in catalog:
		if entry.error == "" and entry.start:
			return entry.pack
	return null

func file_for(pack,slot):
	return "user://"+save_prefix+pack.digest+"_"+slot+".json"

func save(b,slot):
	var path = file_for(b.p,slot)
	var payload = {"schema":2,"hash":b.p.digest,"level":b.p.battle.id,"turn":b.turn,"history":b.history,"loadout":b.p.loadout,"outcome":b.outcome}
	if b.p.is_v2() and b.has_method("to_dict"):
		var lo = b.p.loadout.duplicate(true)
		lo["campaign"] = b.p.campaign.to_dict()
		payload = {"schema":3,"hash":b.p.digest,"level":b.p.battle.id,"turn":b.turn,"history":b.history,"loadout":lo,"outcome":b.outcome,"state":b.to_dict()}
	var raw = JSON.stringify(payload)
	if OS.has_feature("web"):
		var wf = FileAccess.open(path, FileAccess.WRITE)
		if wf == null:
			return false
		wf.store_string(raw)
		wf.close()
		return true
	var file = FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(raw)
	file.close()
	if FileAccess.get_file_as_string(path+".tmp") != raw:
		return false
	if FileAccess.file_exists(path) and DirAccess.copy_absolute(path,path+".bak") != OK:
		return false
	return DirAccess.rename_absolute(path+".tmp",path) == OK

func load_slot(pack,slot):
	var loaded = _read_save(pack,slot)
	if loaded!=null or pack.data.id!="river" or pack.digest!=FileAccess.get_file_as_string(BUNDLED).sha256_text():
		return loaded
	# Replay an old transcript on the geometry that originally resolved it.
	# Never apply an old selection or path to a new or user-modified field.
	var legacy = Pack.new()
	if legacy.read(LEGACY)!="" or legacy.digest==pack.digest:
		return null
	legacy.folder = pack.folder
	return _read_save(legacy,slot)

func _read_save(pack,slot):
	var path = file_for(pack,slot)
	for name in [path,path+".bak"]:
		if not FileAccess.file_exists(name):
			continue
		var parsed = JSON.new()
		if parsed.parse(FileAccess.get_file_as_string(name)) != OK:
			continue
		var data = parsed.data
		if data is Dictionary and data.get("hash") == pack.digest:
			if data.get("schema") == 3 and data.get("state") is Dictionary:
				var stage = pack.instance(data.get("level"),data.get("loadout"))
				if stage==null:
					continue
				var copy = Battle.new(stage)
				if copy.has_method("from_dict") and copy.from_dict(data.state):
					return copy
			elif data.get("schema") == 2:
				var stage = pack.instance(data.get("level"),data.get("loadout"))
				if stage==null:
					continue
				var copy = Battle.new(stage)
				if copy.restore(data.get("history"),data.get("outcome","")):
					return copy
	return null
