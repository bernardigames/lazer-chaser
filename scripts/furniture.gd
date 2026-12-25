extends Node2D
## Placeholder couch and ottoman, drawn inside their collision footprints.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const COUCH_COLOR: Color = Color("#465A69")
const OTTOMAN_COLOR: Color = Color("#625477")
const EDGE_COLOR: Color = Color("#2E2734")
const EDGE_WIDTH: int = 3
const CORNER_RADIUS: int = 8
const CUSHION_COUNT: int = 3
const CUSHION_LIGHTEN: float = 0.08
const COUCH_ARM_WIDTH: float = 26.0
const COUCH_BACK_DEPTH: float = 28.0
const OTTOMAN_INSET: float = 10.0

@export var tuning: Tuning


func _draw() -> void:
	# The couch meets the top wall, so its rear corners are square.
	_draw_block(tuning.couch_rect, COUCH_COLOR, 0)
	var seat: Rect2 = tuning.couch_rect.grow_individual(
		-COUCH_ARM_WIDTH, -COUCH_BACK_DEPTH, -COUCH_ARM_WIDTH, -float(EDGE_WIDTH)
	)
	var cushion_size: Vector2 = Vector2(seat.size.x / CUSHION_COUNT, seat.size.y)
	for index: int in CUSHION_COUNT:
		var corner: Vector2 = seat.position + Vector2(cushion_size.x * index, 0.0)
		_draw_block(Rect2(corner, cushion_size), COUCH_COLOR.lightened(CUSHION_LIGHTEN))

	_draw_block(tuning.ottoman_rect, OTTOMAN_COLOR)
	var top: Rect2 = tuning.ottoman_rect.grow(-OTTOMAN_INSET)
	_draw_block(top, OTTOMAN_COLOR.lightened(CUSHION_LIGHTEN))


func _draw_block(rect: Rect2, color: Color, rear_radius: int = CORNER_RADIUS) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = EDGE_COLOR
	style.set_border_width_all(EDGE_WIDTH)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.corner_radius_top_left = rear_radius
	style.corner_radius_top_right = rear_radius
	draw_style_box(style, rect)
