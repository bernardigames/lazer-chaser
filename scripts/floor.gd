extends Node2D
## Draws the perimeter wall and the tiled floor.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const TILE_COLOR: Color = Color("#AC7056")
const GROUT_COLOR: Color = Color("#935B46")
const WALL_COLOR: Color = Color("#6A4838")

@export var tuning: Tuning


func _draw() -> void:
	var area: Rect2 = tuning.floor_rect
	draw_rect(area.grow(tuning.wall_thickness), WALL_COLOR)
	draw_rect(area, TILE_COLOR)

	# Grout runs along the top and left edge of each tile.
	var x: float = area.position.x
	while x < area.end.x:
		var line: Rect2 = Rect2(x, area.position.y, tuning.grout_width, area.size.y)
		draw_rect(line.intersection(area), GROUT_COLOR)
		x += tuning.tile_size
	var y: float = area.position.y
	while y < area.end.y:
		var line: Rect2 = Rect2(area.position.x, y, area.size.x, tuning.grout_width)
		draw_rect(line.intersection(area), GROUT_COLOR)
		y += tuning.tile_size
