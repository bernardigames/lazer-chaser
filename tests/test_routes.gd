extends "res://tests/base_test.gd"
## Route validation. test_shipped_routes_are_valid checks the game's own data.

const RouteValidator: GDScript = preload("res://scripts/route_validator.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")
const FURNITURE_ERROR: String = "within 11.0 px of the furniture"

var _tuning: Tuning


func test_shipped_routes_are_valid() -> void:
	check_eq(RouteValidator.get_errors(SHIPPED), PackedStringArray(), "route errors")


func test_floor_bounds_include_the_whole_dot() -> void:
	_set_up_arena()
	_check_valid(
		[Vector2(11, 11), Vector2(389, 11), Vector2(389, 289), Vector2(11, 289)],
		"touching the walls"
	)
	_check_error([Vector2(10, 50), Vector2(50, 50)], "waypoint 1 (10.0, 50.0) is off the floor")
	_check_error([Vector2(50, 50), Vector2(50, 290)], "waypoint 2 (50.0, 290.0) is off the floor")
	_check_error([Vector2(50, 50), Vector2(900, 50)], "is off the floor")


func test_segments_keep_clear_of_furniture() -> void:
	_set_up_arena()
	# The couch covers x 100-200 and y 100-150, the ottoman x 300-340 and y 200-240.
	_check_valid([Vector2(50, 89), Vector2(250, 89)], "touching the couch")
	_check_error([Vector2(50, 90), Vector2(250, 90)], "segment 1-2")
	_check_error([Vector2(50, 125), Vector2(250, 125)], FURNITURE_ERROR)
	_check_error([Vector2(320, 180), Vector2(320, 270)], FURNITURE_ERROR)
	_check_error([Vector2(150, 125), Vector2(150, 130)], FURNITURE_ERROR)
	# Past the corner at (200, 150): 10.6 px away is too close, 11.3 px is not.
	_check_error([Vector2(180, 185), Vector2(235, 130)], FURNITURE_ERROR)
	_check_valid([Vector2(180, 186), Vector2(236, 130)], "past the corner")


func test_rim_and_edge_count_toward_the_clearance() -> void:
	# 8 px clears the 7 px disc, but not the 11 px that the whole dot needs.
	var by_wall: PackedVector2Array = [Vector2(8, 50), Vector2(8, 250)]
	var by_couch: PackedVector2Array = [Vector2(60, 92), Vector2(240, 92)]
	_set_up_arena()
	_tuning.dot_rim_width = 0.0
	_tuning.dot_edge_width = 0.0
	_check_valid(by_wall, "8 px from the wall with a bare disc")
	_check_valid(by_couch, "8 px from the couch with a bare disc")
	_set_up_arena()
	_check_error(by_wall, "within 11.0 px of a wall")
	_check_error(by_couch, FURNITURE_ERROR)


func test_shipped_clearance_matches_the_drawn_dot() -> void:
	# 7 px disc, 2 px rim and 2 px edge.
	check_eq(SHIPPED.dot_outer_radius(), 11.0, "clearance")


func test_loop_segment_is_checked() -> void:
	_set_up_arena()
	_check_error([Vector2(50, 125), Vector2(150, 40), Vector2(250, 125)], "segment 3-1")


func test_values_are_checked() -> void:
	_set_up_arena()
	var sweep: Sweep = _make_sweep([Vector2(20, 20), Vector2(80, 20)])
	sweep.speed = 0.0
	sweep.dwell_ticks = [1]
	sweep.preview_ticks = -1
	var errors: PackedStringArray = RouteValidator.get_sweep_errors(sweep, _tuning)
	check_eq(errors.size(), 3, "errors in %s" % [errors])
	sweep = _make_sweep([Vector2(20, 20), Vector2(80, 20)])
	sweep.segment_speeds = [100.0]
	errors = RouteValidator.get_sweep_errors(sweep, _tuning)
	check_eq(errors.size(), 1, "errors in %s" % [errors])
	sweep.segment_speeds = [100.0, 0.0]
	errors = RouteValidator.get_sweep_errors(sweep, _tuning)
	check_eq(errors.size(), 1, "errors in %s" % [errors])
	_check_error([Vector2(20, 20)], "at least 2 waypoints")
	_check_error([Vector2(20, 20), Vector2(20, 20)], "has no length")


func test_values_must_be_finite() -> void:
	_set_up_arena()
	for bad: float in [NAN, INF, -INF]:
		var sweep: Sweep = _make_sweep([Vector2(20, 20), Vector2(80, 20)])
		sweep.speed = bad
		_check_only_error(sweep, "speed must be above 0 and finite")
		sweep.speed = 300.0
		sweep.segment_speeds = [100.0, bad]
		_check_only_error(sweep, "segment speeds must be above 0 and finite")
		sweep = _make_sweep([Vector2(20, 20), Vector2(bad, 20)])
		_check_only_error(sweep, "waypoint 2 %s is not finite" % sweep.waypoints[1])
		sweep = _make_sweep([Vector2(20, bad), Vector2(80, 20)])
		_check_only_error(sweep, "waypoint 1 %s is not finite" % sweep.waypoints[0])


func test_errors_name_the_sweep() -> void:
	_set_up_arena()
	check_eq(RouteValidator.get_errors(_tuning).size(), 1, "no sweeps is an error")
	_tuning.sweeps = [
		_make_sweep([Vector2(20, 20), Vector2(80, 20)]),
		_make_sweep([Vector2(20, 20), Vector2(-80, 20)]),
	]
	var errors: PackedStringArray = RouteValidator.get_errors(_tuning)
	check_eq(errors.size(), 1, "errors in %s" % [errors])
	check(errors[0].begins_with("sweep 2: waypoint 2"), errors[0])


func _set_up_arena() -> void:
	_tuning = Tuning.new()
	_tuning.floor_rect = Rect2(0, 0, 400, 300)
	_tuning.couch_rect = Rect2(100, 100, 100, 50)
	_tuning.ottoman_rect = Rect2(300, 200, 40, 40)
	_tuning.dot_radius = 7.0
	_tuning.dot_rim_width = 2.0
	_tuning.dot_edge_width = 2.0


func _make_sweep(waypoints: PackedVector2Array) -> Sweep:
	var sweep: Sweep = Sweep.new()
	sweep.waypoints = waypoints
	sweep.speed = 300.0
	sweep.dwell_ticks.resize(waypoints.size())
	return sweep


func _check_valid(waypoints: PackedVector2Array, label: String) -> void:
	var errors: PackedStringArray = RouteValidator.get_sweep_errors(_make_sweep(waypoints), _tuning)
	check_eq(errors, PackedStringArray(), label)


func _check_only_error(sweep: Sweep, expected: String) -> void:
	var errors: PackedStringArray = RouteValidator.get_sweep_errors(sweep, _tuning)
	check_eq(errors, PackedStringArray([expected]), "errors")


func _check_error(waypoints: PackedVector2Array, expected: String) -> void:
	var errors: PackedStringArray = RouteValidator.get_sweep_errors(_make_sweep(waypoints), _tuning)
	check(expected in "\n".join(errors), "expected '%s' in %s" % [expected, errors])
