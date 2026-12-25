@tool
extends StyleBox
## A filled, rounded box with a dashed border just inside its edge, which
## StyleBoxFlat cannot draw. Set the content margins like on any StyleBox.

const CORNER_STEPS: int = 8

@export var bg_color: Color = Color.WHITE
@export var border_color: Color = Color.BLACK
@export var border_width: float = 1.0
@export var corner_radius: int = 0
## Adjusted slightly when drawn, so that whole dashes fit around the box.
@export var dash_length: float = 6.0
@export var gap_length: float = 4.0

var _fill: StyleBoxFlat = StyleBoxFlat.new()


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	_fill.bg_color = bg_color
	_fill.set_corner_radius_all(corner_radius)
	_fill.draw(to_canvas_item, rect)
	for dash: PackedVector2Array in get_dashes(rect):
		RenderingServer.canvas_item_add_polyline(
			to_canvas_item, dash, PackedColorArray([border_color]), border_width, true
		)


## Returns the center line of each dash around `rect`, bending with the corners.
func get_dashes(rect: Rect2) -> Array[PackedVector2Array]:
	var dashes: Array[PackedVector2Array] = []
	var outline: PackedVector2Array = _get_outline(rect.grow(-border_width / 2.0))
	var total: float = 0.0
	for index: int in range(1, outline.size()):
		total += outline[index - 1].distance_to(outline[index])
	var count: int = roundi(total / (dash_length + gap_length))
	if count < 1:
		return dashes
	var period: float = total / count
	var drawn: float = period * dash_length / (dash_length + gap_length)

	var dash: PackedVector2Array = [outline[0]]
	var is_drawing: bool = true
	var left: float = drawn
	for index: int in range(1, outline.size()):
		var from: Vector2 = outline[index - 1]
		var to: Vector2 = outline[index]
		while from.distance_to(to) > left:
			from = from.move_toward(to, left)
			if is_drawing:
				dash.append(from)
				dashes.append(dash)
			dash = [from]
			is_drawing = not is_drawing
			left = drawn if is_drawing else period - drawn
		left -= from.distance_to(to)
		if is_drawing:
			dash.append(to)
	return dashes


## Closed outline, clockwise from the left end of the top edge.
func _get_outline(rect: Rect2) -> PackedVector2Array:
	var radius: float = clampf(
		corner_radius - border_width / 2.0, 0.0, minf(rect.size.x, rect.size.y) / 2.0
	)
	var inner: Rect2 = rect.grow(-radius)
	var centers: PackedVector2Array = [
		Vector2(inner.end.x, inner.position.y), inner.end,
		Vector2(inner.position.x, inner.end.y), inner.position,
	]
	var outline: PackedVector2Array = [Vector2(inner.position.x, rect.position.y)]
	for corner: int in 4:
		for step: int in CORNER_STEPS + 1:
			var angle: float = (corner - 1 + float(step) / CORNER_STEPS) * PI / 2.0
			outline.append(centers[corner] + Vector2.from_angle(angle) * radius)
	return outline
