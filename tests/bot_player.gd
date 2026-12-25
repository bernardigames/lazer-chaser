extends Node
## Plays the game through the same controls a person has: it runs along the
## laser's recent trail, jumps when the trail climbs and pounces at teases.
## Used by the full-run tests, the balance report and the screenshots.

const Main: GDScript = preload("res://scripts/main.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")

## Seconds between noticing a tease and pouncing.
var reaction: float = 0.16
var use_pounce: bool = true
## False plays with steering alone and leaves every vault and duck to Ozzie.
var use_jump: bool = true
## Limits steering to eight directions, like a keyboard.
var keyboard: bool = false
var enabled: bool = true

var _main: Main
var _tease_seen: float = 0.0
var _jump_wait: float = 0.0
var _on_trail: bool = false
var _mind_wait: float = 0.0


func setup(main: Main) -> void:
	_main = main
	main.read_input = false
	process_physics_priority = -10


func _physics_process(delta: float) -> void:
	if _main == null or not enabled:
		return
	var ozzie: Ozzie = _main.ozzie
	_jump_wait = maxf(_jump_wait - delta, 0.0)
	_mind_wait = maxf(_mind_wait - delta, 0.0)
	if _main.state != Main.State.PLAYING:
		ozzie.move_input = Vector3.ZERO
		return
	var goal: Vector3 = _goal()
	var steer: Vector3 = goal - ozzie.global_position
	steer.y = 0.0
	if steer.length() < 0.12:
		steer = Vector3.ZERO
	steer = steer.normalized()
	if keyboard and steer != Vector3.ZERO:
		var yaw: float = _main.camera.YAW
		var angle: float = snappedf(atan2(steer.x, steer.z) - yaw, PI / 4.0) + yaw
		steer = Vector3(sin(angle), 0.0, cos(angle))
	ozzie.move_input = steer
	if use_jump and _trail_climbs_ahead(ozzie) and _jump_wait <= 0.0 and not ozzie.airborne:
		ozzie.press_jump()
		_jump_wait = 0.35

	if _main.director.is_teasing():
		_tease_seen += delta
		var tip: Vector3 = _main.director.walker.position
		var away: float = Vector2(
			tip.x - ozzie.global_position.x, tip.z - ozzie.global_position.z
		).length()
		if use_pounce and _tease_seen > reaction and away < 1.9:
			ozzie.press_pounce()
	else:
		_tease_seen = 0.0


## A point on the trail a little past the one nearest Ozzie.
func _goal() -> Vector3:
	var ozzie: Ozzie = _main.ozzie
	var trail_first: bool = (
		not _main.director.has_clear_line() or _main.director.walker.position.y > 0.05
	)
	# Settles on a plan for a moment, as a person does.
	if trail_first != _on_trail and _mind_wait <= 0.0:
		_on_trail = trail_first
		_mind_wait = 0.2
	if not _on_trail:
		return _main.director.walker.position
	var trail: PackedVector3Array = _main.director.walker.recent_points(6.0)
	var nearest: int = 0
	var best: float = INF
	for index: int in trail.size():
		var distance: float = Vector2(
			trail[index].x - ozzie.global_position.x, trail[index].z - ozzie.global_position.z
		).length()
		if distance < best:
			best = distance
			nearest = index
	return trail[maxi(nearest - 5, 0)]


func _trail_climbs_ahead(ozzie: Ozzie) -> bool:
	for point: Vector3 in _main.director.walker.recent_points(6.0):
		var offset: Vector3 = point - ozzie.global_position
		var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
		if offset.y < 0.16 or flat.length() > 0.95 or flat.length() < 0.1:
			continue
		if flat.normalized().dot(ozzie.facing) > 0.6:
			return true
	return false
