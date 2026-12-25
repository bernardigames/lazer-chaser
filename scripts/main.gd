extends Node
## Entry point of the game. Fits the logical frame into the window.
##
## The fit is applied as the canvas transform instead of scaling a parent node,
## so gameplay and physics always run in unscaled logical pixels.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const Run: GDScript = preload("res://scripts/run.gd")
const AudioCues: GDScript = preload("res://scripts/audio_cues.gd")
const AUDIO_CUES_SCENE: PackedScene = preload("res://scenes/audio_cues.tscn")
## Skips to the next sweep in debug builds, without scoring.
const DEBUG_NEXT_SWEEP_KEY: Key = KEY_N

@export var tuning: Tuning

@onready var _sweeps: SweepRunner = $Sweeps
@onready var _pounce: Pounce = $Pounce
var _audio_cues: AudioCues

@onready var _run: Run = $Run
@onready var _ui: CanvasLayer = $UI


func _ready() -> void:
	# Added last, so that it hears each tick's final state.
	_audio_cues = AUDIO_CUES_SCENE.instantiate()
	add_child(_audio_cues)
	_audio_cues.setup(_pounce.ozzie, _pounce, _sweeps, tuning)
	_pounce.won.connect(_audio_cues.play_win)
	_run.state_changed.connect(_on_run_state_changed)
	# Not on every change to PLAYING: resuming the winning lunge keeps its bark.
	_run.run_started.connect(_audio_cues.stop_results)

	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event
	if not OS.is_debug_build() or not key.pressed or key.echo:
		return
	if key.physical_keycode != DEBUG_NEXT_SWEEP_KEY:
		return
	if _run.state == Run.State.PLAYING and not _pounce.has_won():
		_sweeps.advance_sweep()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_fit_to_viewport)
	get_viewport().canvas_transform = Transform2D.IDENTITY
	get_viewport().oversampling_override = 0.0


func _on_run_state_changed(state: Run.State) -> void:
	# The win cue already plays on the winning pounce.
	if state == Run.State.TIMED_OUT:
		_audio_cues.play_timeout()


## Returns the transform that scales `frame` uniformly to fit `available` and
## centers it there.
static func get_fit(available: Vector2, frame: Vector2) -> Transform2D:
	var ratio: Vector2 = available / frame
	var factor: float = minf(ratio.x, ratio.y)
	var margin: Vector2 = (available - frame * factor) / 2.0
	return Transform2D(0.0, Vector2(factor, factor), 0.0, margin)


func _fit_to_viewport() -> void:
	_apply_fit(get_viewport().get_visible_rect().size)


func _apply_fit(available: Vector2) -> void:
	# A minimized window can report no size. A zero scale would have no inverse
	# for pointer input, so the last fit is kept.
	if available.x <= 0.0 or available.y <= 0.0:
		return
	var fit: Transform2D = get_fit(available, tuning.logical_size)
	# Text is otherwise rasterized for the window's own stretch only, and then
	# blurred by the fit. Set first, because a change emits size_changed.
	var stretch: Transform2D = get_viewport().get_stretch_transform()
	get_viewport().oversampling_override = stretch.get_scale().x * fit.get_scale().x
	get_viewport().canvas_transform = fit
	_ui.transform = fit
