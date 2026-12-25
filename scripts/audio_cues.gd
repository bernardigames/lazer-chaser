extends Node
## Plays the sound cues of GDD §6. Call setup() once, then play_win() or
## play_timeout() when a run ends.
##
## Must come after Ozzie, the sweeps and Pounce in the tree, so that each tick
## sees Ozzie's final speed and any lunge that starts on it. Pausing the tree
## freezes gameplay cues. The result cues keep playing, in case the results
## screen pauses the game.

## A cue started. Not emitted while muted.
signal cue_played(stream: AudioStream)

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
## GDD §6: how long the claw taps take to fade out, in seconds.
const CLAW_FADE_TIME: float = 0.10

## Silences everything. One-shots skipped while muted are not made up for
## later, but the claw taps resume if Ozzie is running.
var muted: bool = false:
	set(value):
		muted = value
		if muted and is_node_ready():
			for player: AudioStreamPlayer in find_children("*", "AudioStreamPlayer"):
				player.stop()

var _ozzie: Ozzie
var _pounce: Pounce
var _tuning: Tuning
## Set by a result cue. The next sweep to start clears it.
var _is_run_over: bool = false
## Ozzie's state after the last tick, which is what a new Brake press acts on.
var _last_speed: float = 0.0
var _was_lunging: bool = false
var _was_braking: bool = false

@onready var _claw_taps: AudioStreamPlayer = $ClawTaps
@onready var _scuff: AudioStreamPlayer = $Scuff
@onready var _thump: AudioStreamPlayer = $Thump
@onready var _thump_miss: AudioStreamPlayer = $ThumpMiss
@onready var _click: AudioStreamPlayer = $Click
@onready var _huff: AudioStreamPlayer = $Huff
@onready var _win: AudioStreamPlayer = $Win
@onready var _timeout: AudioStreamPlayer = $Timeout


func _physics_process(delta: float) -> void:
	if _ozzie == null:
		return
	_update_scuff()
	_update_claw_taps(delta)


## Connects the gameplay signals. Call once, after this node is ready.
func setup(ozzie: Ozzie, pounce: Pounce, sweeps: SweepRunner, tuning: Tuning) -> void:
	_ozzie = ozzie
	_pounce = pounce
	_tuning = tuning
	pounce.pounce_started.connect(_on_pounce_started)
	pounce.point_scored.connect(_on_point_scored)
	sweeps.sweep_started.connect(_on_sweep_started)


func play_win() -> void:
	_end_run(_win)


func play_timeout() -> void:
	_end_run(_timeout)


## Cuts off a result cue that is still playing, for a new run.
func stop_results() -> void:
	_win.stop()
	_timeout.stop()


func _end_run(result: AudioStreamPlayer) -> void:
	_is_run_over = true
	_claw_taps.stop()
	_play(result)


func _play(player: AudioStreamPlayer) -> void:
	if muted:
		return
	player.play()
	cue_played.emit(player.stream)


func _update_scuff() -> void:
	var is_braking: bool = Input.is_action_pressed(Ozzie.BRAKE_ACTION)
	if (
		is_braking
		and not _was_braking
		and not _was_lunging
		and not _is_run_over
		and _last_speed > _tuning.brake_scuff_min_speed
	):
		_play(_scuff)
	_was_braking = is_braking
	_was_lunging = _ozzie.is_lunging()
	_last_speed = _ozzie.velocity.length()


func _update_claw_taps(delta: float) -> void:
	if muted or _is_run_over:
		return
	if _ozzie.velocity.length() >= _tuning.claw_loop_min_speed:
		_claw_taps.volume_linear = 1.0
		if not _claw_taps.playing:
			_play(_claw_taps)
	elif _claw_taps.playing:
		_claw_taps.volume_linear = move_toward(
			_claw_taps.volume_linear, 0.0, delta / CLAW_FADE_TIME
		)
		if is_zero_approx(_claw_taps.volume_linear):
			_claw_taps.stop()


func _on_pounce_started(is_hit: bool) -> void:
	_play(_thump if is_hit else _thump_miss)


func _on_point_scored(_total: int) -> void:
	# The win cue replaces the huff on the last point.
	if not _pounce.has_won():
		_play(_huff)


func _on_sweep_started(_sweep_index: int) -> void:
	_is_run_over = false
	_play(_click)
