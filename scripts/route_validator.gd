extends RefCounted
## Checks the sweeps in a tuning resource against the room they run in.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
## Float slack, so a route may exactly touch a wall or furniture.
const TOLERANCE: float = 0.001


## Returns one readable message per problem. Empty means every sweep is valid.
static func get_errors(tuning: Tuning) -> PackedStringArray:
	var errors: PackedStringArray = []
	if tuning.sweeps.is_empty():
		errors.append("there are no sweeps")
	for index: int in tuning.sweeps.size():
		for error: String in get_sweep_errors(tuning.sweeps[index], tuning):
			errors.append("sweep %d: %s" % [index + 1, error])
	return errors


## Waypoints are numbered from 1 in messages, like the table in the GDD.
static func get_sweep_errors(sweep: Sweep, tuning: Tuning) -> PackedStringArray:
	if sweep == null:
		return ["is empty"]
	var errors: PackedStringArray = _get_value_errors(sweep)
	var count: int = sweep.waypoints.size()
	if count < 2:
		errors.append("needs at least 2 waypoints, has %d" % count)
		return errors

	var legal: Rect2 = tuning.floor_rect.grow(TOLERANCE - tuning.dot_radius)
	for index: int in count:
		var from: Vector2 = sweep.waypoints[index]
		var next: int = sweep.get_next_index(index)
		var to: Vector2 = sweep.waypoints[next]
		# The floor is convex, so segments between legal waypoints stay on it.
		if not legal.has_point(from):
			errors.append("waypoint %d %s is off the floor" % [index + 1, from])
		var segment: String = "segment %d-%d %s to %s" % [index + 1, next + 1, from, to]
		if from == to:
			errors.append("%s has no length" % segment)
		for obstacle: Rect2 in tuning.obstacle_rects():
			if _get_distance(from, to, obstacle) < tuning.dot_radius - TOLERANCE:
				errors.append("%s hits the furniture at %s" % [segment, obstacle])
	return errors


static func _get_value_errors(sweep: Sweep) -> PackedStringArray:
	var errors: PackedStringArray = []
	var count: int = sweep.waypoints.size()
	if sweep.segment_speeds.is_empty():
		if sweep.speed <= 0.0:
			errors.append("speed must be above 0")
	elif sweep.segment_speeds.size() != count:
		errors.append("has %d segment speeds for %d waypoints" % [sweep.segment_speeds.size(), count])
	for speed: float in sweep.segment_speeds:
		if speed <= 0.0:
			errors.append("segment speeds must be above 0")
			break
	if sweep.dwell_ticks.size() != count:
		errors.append("has %d dwell times for %d waypoints" % [sweep.dwell_ticks.size(), count])
	for ticks: int in sweep.dwell_ticks:
		if ticks < 0:
			errors.append("dwell times must not be negative")
			break
	if sweep.preview_ticks < 0:
		errors.append("preview must not be negative")
	return errors


## Shortest distance between a segment and a solid rectangle.
static func _get_distance(from: Vector2, to: Vector2, rect: Rect2) -> float:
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
