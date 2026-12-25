extends RefCounted
## Checks the sweeps in a tuning resource against the room they run in.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const Geometry: GDScript = preload("res://scripts/geometry.gd")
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
	var has_finite_route: bool = true
	if count < 2:
		errors.append("needs at least 2 waypoints, has %d" % count)
		return errors

	for index: int in count:
		var waypoint: Vector2 = sweep.waypoints[index]
		if not waypoint.is_finite():
			errors.append("waypoint %d %s is not finite" % [index + 1, waypoint])
			has_finite_route = false
	if not has_finite_route:
		return errors

	var clearance: float = tuning.dot_outer_radius()
	var legal: Rect2 = tuning.floor_rect.grow(TOLERANCE - clearance)
	for index: int in count:
		var from: Vector2 = sweep.waypoints[index]
		var next: int = sweep.get_next_index(index)
		var to: Vector2 = sweep.waypoints[next]
		# The floor is convex, so segments between legal waypoints stay on it.
		if not legal.has_point(from):
			errors.append(
				"waypoint %d %s is off the floor or within %s px of a wall"
				% [index + 1, from, clearance]
			)
		var segment: String = "segment %d-%d %s to %s" % [index + 1, next + 1, from, to]
		if from == to:
			errors.append("%s has no length" % segment)
		for obstacle: Rect2 in tuning.obstacle_rects():
			var distance: float = Geometry.get_segment_rect_distance(from, to, obstacle)
			if distance < clearance - TOLERANCE:
				errors.append(
					"%s is within %s px of the furniture at %s"
					% [segment, clearance, obstacle]
				)
	return errors


static func _get_value_errors(sweep: Sweep) -> PackedStringArray:
	var errors: PackedStringArray = []
	var count: int = sweep.waypoints.size()
	if sweep.segment_speeds.is_empty():
		if not _is_speed_valid(sweep.speed):
			errors.append("speed must be above 0 and finite")
	elif sweep.segment_speeds.size() != count:
		errors.append("has %d segment speeds for %d waypoints" % [sweep.segment_speeds.size(), count])
	for speed: float in sweep.segment_speeds:
		if not _is_speed_valid(speed):
			errors.append("segment speeds must be above 0 and finite")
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


static func _is_speed_valid(speed: float) -> bool:
	return is_finite(speed) and speed > 0.0
