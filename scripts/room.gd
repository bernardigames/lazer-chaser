extends StaticBody2D
## The living room's solid geometry: four walls around the floor, and the
## furniture. The Floor and Furniture children draw it.

const Tuning: GDScript = preload("res://scripts/tuning.gd")

@export var tuning: Tuning


func _ready() -> void:
	var inner: Rect2 = tuning.floor_rect
	var outer: Rect2 = inner.grow(tuning.wall_thickness)
	var side_size: Vector2 = Vector2(tuning.wall_thickness, outer.size.y)
	var cap_size: Vector2 = Vector2(outer.size.x, tuning.wall_thickness)
	_add_solid(Rect2(outer.position, cap_size))
	_add_solid(Rect2(Vector2(outer.position.x, inner.end.y), cap_size))
	_add_solid(Rect2(outer.position, side_size))
	_add_solid(Rect2(Vector2(inner.end.x, outer.position.y), side_size))
	for obstacle: Rect2 in tuning.obstacle_rects():
		_add_solid(obstacle)


func _add_solid(rect: Rect2) -> void:
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect.size
	var collision: CollisionShape2D = CollisionShape2D.new()
	collision.shape = shape
	collision.position = rect.get_center()
	add_child(collision)
