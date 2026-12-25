extends Node2D
## Hollow diamond that previews where the next dot will appear, centered on the
## node's origin.

const DotVisual: GDScript = preload("res://scripts/dot_visual.gd")
const SIZE: float = 16.0
const STROKE_WIDTH: float = 2.0
const KEYLINE_WIDTH: float = 1.0


func _draw() -> void:
	# The stroke's outer corners, not its center line, span SIZE.
	var reach: float = SIZE / 2.0 - STROKE_WIDTH / sqrt(2.0)
	var line: PackedVector2Array = [
		Vector2(reach, 0), Vector2(0, reach), Vector2(-reach, 0), Vector2(0, -reach),
		Vector2(reach, 0),
	]
	draw_polyline(line, DotVisual.EDGE_COLOR, STROKE_WIDTH + KEYLINE_WIDTH * 2.0)
	draw_polyline(line, DotVisual.RIM_COLOR, STROKE_WIDTH)
