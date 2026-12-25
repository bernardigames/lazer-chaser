extends Node2D
## Marks the dot's next waypoint. Drawn pointing right and centered on the
## node's origin; the node is rotated along the route.

const DotVisual: GDScript = preload("res://scripts/dot_visual.gd")
## Light shape, 10 px long and 12 px wide, with 2 px thick arms.
const SHAPE: PackedVector2Array = [
	Vector2(-5, -6), Vector2(-1.94, -6), Vector2(5, 0),
	Vector2(-1.94, 6), Vector2(-5, 6), Vector2(1.94, 0),
]
const KEYLINE_WIDTH: float = 1.0


func _draw() -> void:
	for outline: PackedVector2Array in Geometry2D.offset_polygon(
		SHAPE, KEYLINE_WIDTH, Geometry2D.JOIN_MITER
	):
		draw_colored_polygon(outline, DotVisual.EDGE_COLOR)
	draw_colored_polygon(SHAPE, DotVisual.RIM_COLOR)
