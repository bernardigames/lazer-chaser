extends Control
## HUD strip: score, pounce state and clock. Only reads the game's state, so it
## can refresh at any time. Processes while the tree is paused, for the glyph.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const ActiveInput: GDScript = preload("res://scripts/active_input.gd")
const InputGlyph: GDScript = preload("res://scripts/input_glyph.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const Run: GDScript = preload("res://scripts/run.gd")

@export var tuning: Tuning
@export var run: Run
@export var pounce: Pounce
@export var active_input: ActiveInput

@onready var _score: Label = $Score
@onready var _clock: Label = $Clock
@onready var _state: Label = $Center/State
@onready var _glyph: InputGlyph = $Center/Glyph
@onready var _recovery: ColorRect = $Recovery
@onready var _recovery_width: float = _recovery.size.x


func _ready() -> void:
	refresh()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	_score.text = "Almosts %d/%d" % [pounce.score, tuning.points_to_win]
	_clock.text = str(run.get_whole_seconds_left())
	_glyph.device = active_input.device

	var is_recovering: bool = pounce.recovery_ticks_left > 0
	_recovery.visible = is_recovering
	var recovered: float = 1.0 - float(pounce.recovery_ticks_left) / tuning.recovery_ticks
	_recovery.size.x = _recovery_width * recovered

	_glyph.visible = false
	if not _is_in_play():
		_show_state("", &"HudHint")
	elif pounce.sweeps.is_previewing():
		_show_state("Next sweep", &"HudHint")
	elif is_recovering:
		_show_state("Recovering", &"HudRecovery")
	elif pounce.can_score():
		_show_state("Pounce!", &"HudReady")
	else:
		_show_state("Get close, then pounce", &"HudHint")
		_glyph.visible = true


func _is_in_play() -> bool:
	var is_running: bool = run.state == Run.State.PLAYING or run.state == Run.State.PAUSED
	return is_running and not pounce.has_won()


func _show_state(text: String, style: StringName) -> void:
	_state.text = text
	_state.theme_type_variation = style
