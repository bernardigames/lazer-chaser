extends Node2D
## Runs the dot through the sweeps in the tuning resource.
##
## Each sweep first previews its spawn, unless its preview is 0 ticks. Then the
## dot repeats the route until advance_sweep() or stop() ends the sweep. Signals
## are emitted after the tick's movement, so listeners always see the final
## state of that tick.

## The spawn diamond appeared. The dot is hidden. Not emitted for a preview of 0.
signal preview_started(sweep_index: int)
## The dot appeared at the spawn and made its first move.
signal sweep_started(sweep_index: int)
## An active sweep was ended. Skipping a preview does not emit this.
signal sweep_finished(sweep_index: int)
## The dot arrived at a waypoint and pauses there. Not emitted for a dwell of 0.
signal dwell_started(waypoint_index: int, ticks: int)

## STARTING is the wait for the first active tick when there is no preview.
enum State { STOPPED, PREVIEW, STARTING, ACTIVE }

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const RouteValidator: GDScript = preload("res://scripts/route_validator.gd")
## Slack in px when deciding whether one tick of travel reaches the waypoint.
const ARRIVAL_TOLERANCE: float = 0.000001

@export var tuning: Tuning

## Index into tuning.sweeps of the current sweep.
var sweep_index: int = 0
## Center of the dot in logical pixels. The spawn point during a preview, and
## zero before the runner is ready.
var dot_position: Vector2:
	get:
		return Vector2.ZERO if _dot == null else _dot.position

var _state: State = State.STOPPED
var _is_valid: bool = false
var _preview_ticks_left: int = 0
var _dwell_ticks_left: int = 0
## Waypoint the current segment leaves. While dwelling, the one paused on.
var _origin_index: int = 0
## Distance covered on the current segment. Kept as a 64-bit float, instead of
## accumulating the 32-bit position, so that arrival ticks are exact.
var _travelled: float = 0.0

@onready var _dot: Node2D = $Dot
@onready var _chevron: Node2D = $Chevron
@onready var _diamond: Node2D = $Diamond


func _ready() -> void:
	var errors: PackedStringArray = RouteValidator.get_errors(tuning)
	_is_valid = errors.is_empty()
	for error: String in errors:
		push_error("Invalid route data, %s" % error)
	restart()


func _physics_process(delta: float) -> void:
	if _state == State.STOPPED:
		return
	if _preview_ticks_left > 0:
		_preview_ticks_left -= 1
		return
	var is_first_move: bool = _state != State.ACTIVE
	_state = State.ACTIVE

	var has_arrived: bool = _advance_dot(delta)
	_update_cues()
	if is_first_move:
		sweep_started.emit(sweep_index)
	if has_arrived and _dwell_ticks_left > 0:
		dwell_started.emit(_origin_index, _dwell_ticks_left)


## True while the dot is on the floor, moving or dwelling.
func is_dot_active() -> bool:
	return _state == State.ACTIVE


func is_previewing() -> bool:
	return _state == State.PREVIEW


func is_dwelling() -> bool:
	return is_dot_active() and _dwell_ticks_left > 0


## Starts over from the first sweep.
func restart() -> void:
	stop()
	_begin_sweep(0)


## Ends the current sweep and begins the next one. The last sweep is followed
## by the first; call stop() instead when the run is over.
func advance_sweep() -> void:
	var next: int = (sweep_index + 1) % maxi(tuning.sweeps.size(), 1)
	stop()
	_begin_sweep(next)


## Ends the current sweep and hides the dot and its cues.
func stop() -> void:
	var was_active: bool = is_dot_active()
	_state = State.STOPPED
	_update_cues()
	if was_active:
		sweep_finished.emit(sweep_index)


func _begin_sweep(index: int) -> void:
	if not _is_valid:
		return
	sweep_index = index
	var sweep: Sweep = tuning.sweeps[index]
	_state = State.PREVIEW if sweep.preview_ticks > 0 else State.STARTING
	_preview_ticks_left = sweep.preview_ticks
	_dwell_ticks_left = 0
	_origin_index = 0
	_travelled = 0.0
	_dot.position = sweep.waypoints[0]
	_update_cues()
	if is_previewing():
		preview_started.emit(index)


## Moves or dwells for one tick. Returns true on arrival at a waypoint, where
## the rest of the tick's travel is discarded.
func _advance_dot(delta: float) -> bool:
	if _dwell_ticks_left > 0:
		_dwell_ticks_left -= 1
		return false
	var sweep: Sweep = tuning.sweeps[sweep_index]
	var origin: Vector2 = sweep.waypoints[_origin_index]
	var destination_index: int = sweep.get_next_index(_origin_index)
	var destination: Vector2 = sweep.waypoints[destination_index]
	var length: float = _get_length(destination - origin)

	_travelled += sweep.get_segment_speed(_origin_index) * delta
	if _travelled < length - ARRIVAL_TOLERANCE:
		_dot.position = origin.lerp(destination, _travelled / length)
		return false
	_dot.position = destination
	_origin_index = destination_index
	_travelled = 0.0
	_dwell_ticks_left = sweep.dwell_ticks[destination_index]
	return true


## Like Vector2.length(), but with 64-bit precision.
func _get_length(offset: Vector2) -> float:
	var x: float = offset.x
	var y: float = offset.y
	return sqrt(x * x + y * y)


func _update_cues() -> void:
	_dot.visible = is_dot_active()
	_diamond.visible = is_previewing()
	_diamond.position = _dot.position
	_chevron.visible = false
	if not is_dot_active():
		return
	# On arrival the next segment becomes current at once, so during a dwell
	# this already points out the following waypoint.
	var sweep: Sweep = tuning.sweeps[sweep_index]
	var origin: Vector2 = sweep.waypoints[_origin_index]
	var destination: Vector2 = sweep.waypoints[sweep.get_next_index(_origin_index)]
	_chevron.position = destination
	_chevron.rotation = origin.angle_to_point(destination)
	_chevron.visible = _dot.position.distance_to(destination) > tuning.chevron_hide_distance
