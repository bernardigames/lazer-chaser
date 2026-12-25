extends RefCounted
## Best score and settings, kept in one small file under user://.

const DEFAULT_PATH: String = "user://lazer_chaser_3d.cfg"

var best_score: int = 0
var music_level: float = 0.8
var effects_level: float = 1.0
var reduced_motion: bool = false
var path: String = DEFAULT_PATH


func load_file() -> void:
	var file: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return
	best_score = maxi(int(file.get_value("scores", "best", 0)), 0)
	music_level = clampf(float(file.get_value("settings", "music", 0.8)), 0.0, 1.0)
	effects_level = clampf(float(file.get_value("settings", "effects", 1.0)), 0.0, 1.0)
	reduced_motion = bool(file.get_value("settings", "reduced_motion", false))


func save_file() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("scores", "best", best_score)
	file.set_value("settings", "music", music_level)
	file.set_value("settings", "effects", effects_level)
	file.set_value("settings", "reduced_motion", reduced_motion)
	if file.save(path) != OK:
		push_warning("Could not save %s" % path)


## Records a finished run. Returns true for a new personal best.
func submit(score: int) -> bool:
	if score <= best_score:
		return false
	best_score = score
	return true
