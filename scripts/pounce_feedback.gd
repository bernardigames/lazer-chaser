extends Node2D
## Placeholder feedback: "Almost!" with a ripple where the dot was caught, and
## "Miss!" above Ozzie. Counted in physics ticks, so pausing freezes it.
##
## Comes before Pounce in the tree, so the countdown starts on the next tick.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const RIPPLE_COLOR: Color = Color("#FFF7EB")
const RIPPLE_WIDTH: float = 3.0
const RIPPLE_POINTS: int = 49
const RIPPLE_END_RADIUS: float = 36.0
## Gap between the label and the spot it belongs to.
const LABEL_GAP: float = 24.0

@export var tuning: Tuning
@export var pounce: Pounce

var _label_ticks_left: int = 0
var _ripple_ticks_left: int = 0
var _ripple_center: Vector2

@onready var _label: Label = $Label


func _ready() -> void:
	pounce.point_scored.connect(_on_point_scored)
	pounce.pounce_missed.connect(_on_pounce_missed)


func _physics_process(_delta: float) -> void:
	if _label_ticks_left > 0:
		_label_ticks_left -= 1
		_label.visible = _label_ticks_left > 0
	if _ripple_ticks_left > 0:
		_ripple_ticks_left -= 1
		queue_redraw()


## Clears the label and the ripple.
func reset() -> void:
	_label_ticks_left = 0
	_ripple_ticks_left = 0
	_label.hide()
	queue_redraw()


func _draw() -> void:
	if _ripple_ticks_left == 0:
		return
	var remaining: float = float(_ripple_ticks_left) / tuning.ripple_ticks
	var radius: float = lerpf(RIPPLE_END_RADIUS, tuning.dot_radius, remaining)
	var color: Color = Color(RIPPLE_COLOR, remaining)
	draw_arc(_ripple_center, radius, 0.0, TAU, RIPPLE_POINTS, color, RIPPLE_WIDTH)


func _on_point_scored(_total: int) -> void:
	_show_label("Almost!", pounce.target_position)
	_ripple_center = pounce.target_position
	_ripple_ticks_left = tuning.ripple_ticks
	queue_redraw()


func _on_pounce_missed() -> void:
	_show_label("Miss!", pounce.ozzie.position)


func _show_label(text: String, where: Vector2) -> void:
	_label.text = text
	_label.reset_size()
	var corner: Vector2 = where - Vector2(_label.size.x / 2.0, _label.size.y + LABEL_GAP)
	var area: Rect2 = tuning.floor_rect
	_label.position = corner.clamp(area.position, area.end - _label.size)
	_label.visible = true
	_label_ticks_left = tuning.feedback_ticks
