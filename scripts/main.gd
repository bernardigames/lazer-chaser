extends Node
## Entry point of the game. Fits the logical frame into the window.
##
## The fit is applied as the canvas transform instead of scaling a parent node,
## so gameplay and physics always run in unscaled logical pixels.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
## Skips to the next sweep in debug builds, without scoring.
const DEBUG_NEXT_SWEEP_KEY: Key = KEY_N

@export var tuning: Tuning

@onready var _sweeps: SweepRunner = $Sweeps
@onready var _pounce: Pounce = $Pounce
@onready var _ui: CanvasLayer = $UI
@onready var _title_label: Label = %TitleLabel


func _ready() -> void:
	_title_label.text = ProjectSettings.get_setting("application/config/name")
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event
	if not OS.is_debug_build() or not key.pressed or key.echo:
		return
	if key.physical_keycode == DEBUG_NEXT_SWEEP_KEY and not _pounce.has_won():
		_sweeps.advance_sweep()


func _exit_tree() -> void:
	get_viewport().canvas_transform = Transform2D.IDENTITY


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
	get_viewport().canvas_transform = fit
	_ui.transform = fit
