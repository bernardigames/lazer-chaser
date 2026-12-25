extends RefCounted
## Geometry shared by the route checks and the pounce's line of sight.

## Float slack in px. Closest points on crossing lines may differ this much.
const TOLERANCE: float = 0.001


## Shortest distance between a segment and a solid rectangle.
static func get_segment_rect_distance(from: Vector2, to: Vector2, rect: Rect2) -> float:
	if rect.has_point(from) or rect.has_point(to):
		return 0.0
	var corners: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]
	var shortest: float = INF
	for index: int in corners.size():
		var nearest: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
			from, to, corners[index], corners[(index + 1) % corners.size()]
		)
		shortest = minf(shortest, nearest[0].distance_to(nearest[1]))
	return shortest


## True if the segment crosses or touches none of the rectangles.
static func is_segment_clear(from: Vector2, to: Vector2, rects: Array[Rect2]) -> bool:
	for rect: Rect2 in rects:
		if get_segment_rect_distance(from, to, rect) <= TOLERANCE:
			return false
	return true
