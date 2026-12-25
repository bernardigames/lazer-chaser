extends Node2D
## The laser dot, drawn around the node's origin.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const CORE_COLOR: Color = Color("#FFD8DF")
const LASER_COLOR: Color = Color("#FF344F")
const RIM_COLOR: Color = Color("#FFF7EB")
const EDGE_COLOR: Color = Color("#310B19")
const CORE_RADIUS: float = 5.0
## Width of the light rim, and of the dark edge around it.
const RING_WIDTH: float = 2.0

@export var tuning: Tuning


func _draw() -> void:
	var radius: float = tuning.dot_radius
	draw_circle(Vector2.ZERO, radius + RING_WIDTH * 2.0, EDGE_COLOR)
	draw_circle(Vector2.ZERO, radius + RING_WIDTH, RIM_COLOR)
	draw_circle(Vector2.ZERO, radius, LASER_COLOR)
	draw_circle(Vector2.ZERO, CORE_RADIUS, CORE_COLOR)
