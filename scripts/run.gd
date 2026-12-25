extends Node
## Flow of one run: title, play, pause and the two results, plus the clock.
##
## Must come after Pounce in the tree, so that a point on the last tick is
## counted before the clock runs out. Processes while the tree is paused, to
## hear the unpause.

signal state_changed(state: State)
## A run began from the title or a result. Not emitted on resuming.
signal run_started
## A result has been open for long enough to accept Retry.
signal retry_enabled

## PLAYING includes the lunge after the winning point, with the clock stopped.
enum State { TITLE, PLAYING, PAUSED, WON, TIMED_OUT }

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const PounceFeedback: GDScript = preload("res://scripts/pounce_feedback.gd")
const PAUSE_ACTION: StringName = &"pause"
const TICKS_PER_SECOND: float = 60.0

@export var tuning: Tuning
@export var ozzie: Ozzie
@export var sweeps: SweepRunner
@export var pounce: Pounce
@export var feedback: PounceFeedback

var state: State = State.TITLE
var ticks_left: int = 0
## Ticks until an open result accepts Retry.
var retry_ticks_left: int = 0

var _is_clock_running: bool = false


func _ready() -> void:
	ticks_left = tuning.run_ticks
	_freeze_play()


func _exit_tree() -> void:
	if state == State.PAUSED:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(PAUSE_ACTION):
		return
	if state == State.PLAYING:
		pause()
	elif state == State.PAUSED:
		resume()


func _physics_process(_delta: float) -> void:
	if retry_ticks_left > 0:
		retry_ticks_left -= 1
		if retry_ticks_left == 0:
			retry_enabled.emit()
	if state != State.PLAYING:
		return
	if _is_clock_running:
		# The winning tick still takes its time off the clock.
		ticks_left -= 1
		if pounce.has_won():
			_is_clock_running = false
		elif ticks_left == 0:
			_end(State.TIMED_OUT)
			return
	if ozzie.is_halted:
		_end(State.WON)


## Starts a run from the title or a result, with every starting value restored.
func start_run() -> void:
	ozzie.reset()
	pounce.reset()
	feedback.reset()
	sweeps.restart()
	ticks_left = tuning.run_ticks
	retry_ticks_left = 0
	_is_clock_running = true
	run_started.emit()
	_set_state(State.PLAYING)


func pause() -> void:
	if state == State.PLAYING:
		get_tree().paused = true
		_set_state(State.PAUSED)


func resume() -> void:
	if state == State.PAUSED:
		get_tree().paused = false
		_set_state(State.PLAYING)


## Does what the open panel's button says. Dropped while Retry is disabled.
func confirm() -> void:
	if state == State.PAUSED:
		resume()
	elif state != State.PLAYING and retry_ticks_left == 0:
		start_run()


func get_seconds_left() -> float:
	return ticks_left / TICKS_PER_SECOND


## Time left as shown to the player: 0 only once the clock has run out.
func get_whole_seconds_left() -> int:
	return ceili(get_seconds_left())


func _end(result: State) -> void:
	_freeze_play()
	retry_ticks_left = tuning.retry_delay_ticks
	_set_state(result)


## The tree is not paused, so that the last label and ripple can finish.
func _freeze_play() -> void:
	_is_clock_running = false
	ozzie.is_halted = true
	sweeps.stop()
	pounce.stop()


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)
