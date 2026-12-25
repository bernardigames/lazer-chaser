extends Node2D
## Pounce range around the node's origin: thin and dashed, or thick and solid
## while a pounce can score.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const RING_COLOR: Color = Color("#FFF7EB")
const EDGE_COLOR: Color = Color("#36202A")
const DASHED_WIDTH: float = 1.0
const READY_WIDTH: float = 3.0
const EDGE_WIDTH: float = 1.0
const DASH_COUNT: int = 24
const DASH_POINTS: int = 5
const RING_POINTS: int = 97

@export var tuning: Tuning

var is_ready: bool = false:
	set(value):
		if value != is_ready:
			is_ready = value
			queue_redraw()


func _draw() -> void:
	if is_ready:
		_draw_ring_arc(0.0, TAU, RING_POINTS, READY_WIDTH)
		return
	var step: float = TAU / DASH_COUNT
	for index: int in DASH_COUNT:
		_draw_ring_arc(step * index, step * (index + 0.5), DASH_POINTS, DASHED_WIDTH)


func _draw_ring_arc(from: float, to: float, points: int, width: float) -> void:
	var radius: float = tuning.pounce_range
	draw_arc(Vector2.ZERO, radius, from, to, points, EDGE_COLOR, width + EDGE_WIDTH * 2.0)
	draw_arc(Vector2.ZERO, radius, from, to, points, RING_COLOR, width)
