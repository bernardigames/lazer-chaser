extends Node
## Pounce rules: when a press counts, whether it hits, recovery and the score.
##
## Must come after Ozzie and the sweeps in the tree, so that a press is tested
## against the positions both have reached on that tick. Signals are emitted
## once all state is final, including the sweep that a hit replaces.

## A press was accepted. Emitted before point_scored or pounce_missed.
signal pounce_started(hit: bool)
signal point_scored(total: int)
signal pounce_missed
## Recovery ran out, or a new sweep cut it short.
signal recovery_finished
## The last point was scored. Ozzie still finishes his lunge, then halts.
signal won

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const RangeRing: GDScript = preload("res://scripts/range_ring.gd")
const Geometry: GDScript = preload("res://scripts/geometry.gd")
const POUNCE_ACTION: StringName = &"action_primary"

@export var tuning: Tuning
@export var ozzie: Ozzie
@export var sweeps: SweepRunner
@export var range_ring: RangeRing

var score: int = 0
var recovery_ticks_left: int = 0
## Where the dot was when the latest pounce was tested.
var target_position: Vector2

## A press since the last tick. Every tick clears it, so none is ever queued.
var _is_pressed: bool = false


func _ready() -> void:
	sweeps.preview_started.connect(_on_new_sweep)
	# Covers sweeps without a preview.
	sweeps.sweep_started.connect(_on_new_sweep)
	_update_visuals()


# Reading events instead of the action's state ignores presses consumed by the
# GUI, and accepts one device's press while another device holds the action.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(POUNCE_ACTION):
		_is_pressed = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_is_pressed = false


func _physics_process(_delta: float) -> void:
	if recovery_ticks_left > 0:
		recovery_ticks_left -= 1
		if recovery_ticks_left == 0:
			recovery_finished.emit()
	if _is_pressed and can_pounce():
		_pounce()
	_is_pressed = false
	if has_won() and not ozzie.is_lunging():
		ozzie.is_halted = true
	_update_visuals()


## Returns to the start of a run, without signals. Call after Ozzie's reset.
func reset() -> void:
	score = 0
	stop()


## Drops recovery and any unread press, without signals. Keeps the score.
func stop() -> void:
	recovery_ticks_left = 0
	_is_pressed = false
	_update_visuals()


func has_won() -> bool:
	return score >= tuning.points_to_win


## True if a press would be accepted, whether or not it would hit.
func can_pounce() -> bool:
	return (
		sweeps.is_dot_active()
		and recovery_ticks_left == 0
		and not ozzie.is_lunging()
		and not has_won()
	)


## True if a press would score from the current positions.
func can_score() -> bool:
	return can_pounce() and _is_dot_catchable()


func _is_dot_catchable() -> bool:
	var from: Vector2 = ozzie.position
	var to: Vector2 = sweeps.dot_position
	return (
		from.distance_to(to) <= tuning.pounce_range
		and Geometry.is_segment_clear(from, to, tuning.obstacle_rects())
	)


func _pounce() -> void:
	var is_hit: bool = _is_dot_catchable()
	target_position = sweeps.dot_position
	var offset: Vector2 = target_position - ozzie.position
	if not offset.is_zero_approx():
		ozzie.facing = offset.normalized()

	if not is_hit:
		ozzie.start_lunge(tuning.lunge_miss_speed, tuning.lunge_ticks)
		recovery_ticks_left = tuning.recovery_ticks
		pounce_started.emit(false)
		pounce_missed.emit()
		return

	ozzie.start_lunge(tuning.lunge_hit_speed, tuning.lunge_ticks)
	score += 1
	if has_won():
		sweeps.stop()
	else:
		sweeps.advance_sweep()
	pounce_started.emit(true)
	point_scored.emit(score)
	if has_won():
		won.emit()


func _on_new_sweep(_sweep_index: int) -> void:
	if recovery_ticks_left > 0:
		recovery_ticks_left = 0
		recovery_finished.emit()


func _update_visuals() -> void:
	range_ring.position = ozzie.position
	range_ring.visible = sweeps.is_dot_active()
	range_ring.is_ready = can_score()

	var pose: OzzieVisual.Pose = OzzieVisual.Pose.RUN
	if ozzie.is_lunging():
		pose = OzzieVisual.Pose.STRETCH
	elif recovery_ticks_left > 0:
		pose = OzzieVisual.Pose.SPLAY
	elif has_won():
		pose = OzzieVisual.Pose.WIN
	ozzie.set_pose(pose)
