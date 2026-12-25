extends RefCounted
## Finds art and audio by GDD filename, with nothing required to exist.
##
## Imported resources are used when Godot has imported them. A file that has
## only just landed on disk, with no import yet, is parsed at runtime instead,
## so new models and sounds show up on the next launch. Callers get null for
## anything missing and supply their own fallback.

const MODEL_DIR: String = "res://assets/models/"
const AUDIO_DIR: String = "res://assets/audio/"

## Tests set this to exercise the fallback art and silent audio.
var ignore_files: bool = false

var _models: Dictionary[String, PackedScene] = {}
var _sounds: Dictionary[String, AudioStream] = {}


## Returns a new instance of `<stem>.glb`, or null.
func instantiate_model(stem: String) -> Node3D:
	if ignore_files:
		return null
	if not _models.has(stem):
		_models[stem] = _load_model(MODEL_DIR + stem + ".glb")
	var scene: PackedScene = _models[stem]
	return scene.instantiate() as Node3D if scene != null else null


## Returns the sound `<stem>.wav` or `<stem>.ogg`, or null.
func sound(stem: String) -> AudioStream:
	if ignore_files:
		return null
	if not _sounds.has(stem):
		_sounds[stem] = _load_sound(stem)
	return _sounds[stem]


## Forgets the loaded sounds. They load again if asked for.
func release_sounds() -> void:
	_sounds.clear()


func _load_model(path: String) -> PackedScene:
	if _is_imported(path):
		return load(path) as PackedScene
	if not FileAccess.file_exists(path):
		return null
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	var root: Node = document.generate_scene(state)
	if root == null:
		return null
	_own_children(root, root)
	var scene: PackedScene = PackedScene.new()
	var packed: Error = scene.pack(root)
	root.free()
	return scene if packed == OK else null


func _own_children(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = root
		_own_children(child, root)


func _load_sound(stem: String) -> AudioStream:
	var stream: AudioStream = null
	for extension: String in [".wav", ".ogg"]:
		var path: String = AUDIO_DIR + stem + extension
		if _is_imported(path):
			stream = load(path) as AudioStream
		elif FileAccess.file_exists(path):
			if extension == ".wav":
				stream = AudioStreamWAV.load_from_file(path)
			else:
				stream = AudioStreamOggVorbis.load_from_file(path)
		if stream != null:
			break
	if stream != null and stem.contains("_loop"):
		_set_looping(stream)
	return stream


func _set_looping(stream: AudioStream) -> void:
	var wav: AudioStreamWAV = stream as AudioStreamWAV
	if wav != null:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	var ogg: AudioStreamOggVorbis = stream as AudioStreamOggVorbis
	if ogg != null:
		ogg.loop = true


## True when the .import file points at converted data that really exists.
## ResourceLoader.exists() alone is also true for a fresh checkout whose import
## cache has not been built, and loading then logs errors.
func _is_imported(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var settings: ConfigFile = ConfigFile.new()
	if settings.load(path + ".import") != OK:
		return false
	var converted: String = settings.get_value("remap", "path", "")
	return not converted.is_empty() and FileAccess.file_exists(converted)
