extends RefCounted

# External pack media loader with safe path checks and automatic fallback.
const MAX_IMAGE_BYTES = 16777216
const MAX_AUDIO_BYTES = 33554432
const IMAGE_EXTS = ["png", "jpg", "jpeg", "webp"]

var _image_cache = {}
var _audio_cache = {}

static func _safe_token(token: String) -> bool:
	return not token.is_empty() and token.is_valid_filename() and token == token.get_file()

func clear():
	_image_cache.clear()
	_audio_cache.clear()

func load_image(folder: String, subdir: String, stem: String) -> Texture2D:
	if folder.is_empty() or not _safe_token(subdir) or not _safe_token(stem):
		return null
	var key = folder + "|" + subdir + "|" + stem
	if key in _image_cache:
		return _image_cache[key]
	_image_cache[key] = null
	for ext in IMAGE_EXTS:
		var path = folder.path_join(subdir).path_join(stem + "." + ext)
		if not FileAccess.file_exists(path):
			continue
		var file = FileAccess.open(path, FileAccess.READ)
		if not file or file.get_length() > MAX_IMAGE_BYTES:
			continue
		var img = Image.new()
		var bytes = file.get_buffer(file.get_length())
		var result = ERR_INVALID_DATA
		match ext:
			"png": result = img.load_png_from_buffer(bytes)
			"jpg", "jpeg": result = img.load_jpg_from_buffer(bytes)
			"webp": result = img.load_webp_from_buffer(bytes)
		if result == OK and not img.is_empty():
			_image_cache[key] = ImageTexture.create_from_image(img)
			break
	return _image_cache[key]

func portrait(folder: String, id: String, mood: String = "") -> Texture2D:
	if not mood.is_empty() and mood != "normal":
		var mood_tex = load_image(folder, "portraits", id + "_" + mood)
		if mood_tex != null:
			return mood_tex
	return load_image(folder, "portraits", id)

func cutin(folder: String, id: String, tag: String = "") -> Texture2D:
	if not tag.is_empty():
		var tagged = load_image(folder, "cutins", id + "_" + tag)
		if tagged != null:
			return tagged
	var base = load_image(folder, "cutins", id)
	if base != null:
		return base
	return portrait(folder, id, tag)

func unit_sprite(folder: String, id: String, pose: String = "idle") -> Texture2D:
	if not pose.is_empty() and pose != "idle":
		var posed = load_image(folder, "sprites", id + "_" + pose)
		if posed != null:
			return posed
	return load_image(folder, "sprites", id)

func bgm(folder: String, track_id: String) -> AudioStream:
	if folder.is_empty() or not _safe_token(track_id):
		return null
	var key = folder + "|bgm|" + track_id
	if key in _audio_cache:
		return _audio_cache[key]
	_audio_cache[key] = null
	var ogg_path = folder.path_join("bgm").path_join(track_id + ".ogg")
	if FileAccess.file_exists(ogg_path):
		var f = FileAccess.open(ogg_path, FileAccess.READ)
		if f and f.get_length() <= MAX_AUDIO_BYTES:
			f.close()
			var stream = AudioStreamOggVorbis.load_from_file(ogg_path)
			if stream != null:
				_audio_cache[key] = stream
				return stream
	return null
