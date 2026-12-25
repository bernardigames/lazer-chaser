extends Control
## Start, pause and result panels. Covers the frame while one is open, so that
## clicks beside a panel do not reach the floor. Processes while the tree is
## paused.
##
## Buttons act on release, so the press that confirms is over before play goes
## on. Retry also needs a press that began while it was enabled: a mouse press
## on a disabled button would otherwise act if it is released after the delay.

const ActiveInput: GDScript = preload("res://scripts/active_input.gd")
const InputGlyph: GDScript = preload("res://scripts/input_glyph.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const Run: GDScript = preload("res://scripts/run.gd")
const SteeringInput: GDScript = preload("res://scripts/steering_input.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const HEADINGS: Dictionary[Run.State, String] = {
	Run.State.WON: "Three almosts!",
	Run.State.TIMED_OUT: "The dot got away",
}
## Kept clear between the win panel and Ozzie's silhouette. Covers his shadow.
const POSE_MARGIN: float = 8.0

@export var tuning: Tuning
@export var run: Run
@export var pounce: Pounce
@export var active_input: ActiveInput
@export var glyphs: Array[InputGlyph]

## A press on Retry began while it was enabled.
var _is_retry_armed: bool = false

@onready var _floor: Container = $Floor
@onready var _start_panel: Control = %StartPanel
@onready var _pause_panel: Control = %PausePanel
@onready var _result_panel: Control = %ResultPanel
@onready var _start_button: Button = %StartButton
@onready var _resume_button: Button = %ResumeButton
@onready var _retry_button: Button = %RetryButton
@onready var _result_heading: Label = %ResultHeading
@onready var _result_summary: Label = %ResultSummary


func _ready() -> void:
	_start_button.pressed.connect(run.confirm)
	_resume_button.pressed.connect(run.confirm)
	_retry_button.button_down.connect(_on_retry_button_down)
	_retry_button.pressed.connect(_on_retry_pressed)
	run.state_changed.connect(_on_state_changed)
	run.retry_enabled.connect(_on_retry_enabled)
	# Emitted after the container has centered its panels.
	_floor.sort_children.connect(_keep_win_pose_visible)
	active_input.device_changed.connect(_on_device_changed)
	_on_device_changed(active_input.device)
	_on_state_changed(run.state)


func _on_state_changed(state: Run.State) -> void:
	var has_result: bool = HEADINGS.has(state)
	visible = state != Run.State.PLAYING
	_start_panel.visible = state == Run.State.TITLE
	_pause_panel.visible = state == Run.State.PAUSED
	_result_panel.visible = has_result
	if has_result:
		_result_heading.text = HEADINGS[state]
		_result_summary.text = "Almosts %d/%d  ·  %d s left" % [
			pounce.score, tuning.points_to_win, run.get_whole_seconds_left(),
		]
	_set_retry_enabled(run.retry_ticks_left == 0)
	for button: Button in [_start_button, _resume_button, _retry_button]:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()


func _on_retry_button_down() -> void:
	_is_retry_armed = true


func _on_retry_pressed() -> void:
	if _is_retry_armed:
		run.confirm()


func _on_retry_enabled() -> void:
	_set_retry_enabled(true)
	_retry_button.grab_focus()


## A click would otherwise focus the button even while it is disabled.
func _set_retry_enabled(is_enabled: bool) -> void:
	_is_retry_armed = false
	_retry_button.disabled = not is_enabled
	_retry_button.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE


## Moves the win panel beside Ozzie if it would cover him, to the roomier side.
func _keep_win_pose_visible() -> void:
	if run.state != Run.State.WON:
		return
	var pose: Rect2 = run.ozzie.get_pose_bounds().grow(POSE_MARGIN)
	var frame: Rect2 = _floor.get_rect()
	var panel: Rect2 = _result_panel.get_rect()
	panel.position += frame.position
	if not panel.intersects(pose):
		return
	var has_more_room_left: bool = pose.position.x - frame.position.x > frame.end.x - pose.end.x
	var left: float = pose.position.x - panel.size.x if has_more_room_left else pose.end.x
	left = clampf(left, frame.position.x, frame.end.x - panel.size.x)
	_result_panel.position.x = left - frame.position.x


func _on_device_changed(device: SteeringInput.Device) -> void:
	for glyph: InputGlyph in glyphs:
		glyph.device = device
