extends "res://tests/base_test.gd"
## Route validation. test_shipped_routes_are_valid checks the game's own data.

const RouteValidator: GDScript = preload("res://scripts/route_validator.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")

var _tuning: Tuning


func test_shipped_routes_are_valid() -> void:
	check_eq(RouteValidator.get_errors(SHIPPED), PackedStringArray(), "route errors")


func test_floor_bounds_include_the_dot_radius() -> void:
	_set_up_arena()
	_check_valid([Vector2(7, 7), Vector2(393, 7), Vector2(393, 293), Vector2(7, 293)], "touching the walls")
	_check_error([Vector2(6, 50), Vector2(50, 50)], "waypoint 1 (6.0, 50.0) is off the floor")
	_check_error([Vector2(50, 50), Vector2(50, 294)], "waypoint 2 (50.0, 294.0) is off the floor")
	_check_error([Vector2(50, 50), Vector2(900, 50)], "is off the floor")


func test_segments_keep_clear_of_furniture() -> void:
	_set_up_arena()
	# The couch covers x 100-200 and y 100-150, the ottoman x 300-340 and y 200-240.
	_check_valid([Vector2(50, 93), Vector2(250, 93)], "touching the couch")
	_check_error([Vector2(50, 94), Vector2(250, 94)], "segment 1-2")
	_check_error([Vector2(50, 125), Vector2(250, 125)], "hits the furniture")
	_check_error([Vector2(320, 180), Vector2(320, 270)], "hits the furniture")
	_check_error([Vector2(150, 125), Vector2(150, 130)], "hits the furniture")
	# Past the corner at (200, 150): 5 px away hits, 7.1 px away does not.
	_check_error([Vector2(180, 177), Vector2(227, 130)], "hits the furniture")
	_check_valid([Vector2(180, 180), Vector2(230, 130)], "past the corner")


func test_loop_segment_is_checked() -> void:
	_set_up_arena()
	_check_error([Vector2(50, 125), Vector2(150, 50), Vector2(250, 125)], "segment 3-1")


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


func _make_sweep(waypoints: PackedVector2Array) -> Sweep:
	var sweep: Sweep = Sweep.new()
	sweep.waypoints = waypoints
	sweep.speed = 300.0
	sweep.dwell_ticks.resize(waypoints.size())
	return sweep


func _check_valid(waypoints: PackedVector2Array, label: String) -> void:
	var errors: PackedStringArray = RouteValidator.get_sweep_errors(_make_sweep(waypoints), _tuning)
	check_eq(errors, PackedStringArray(), label)


func _check_error(waypoints: PackedVector2Array, expected: String) -> void:
	var errors: PackedStringArray = RouteValidator.get_sweep_errors(_make_sweep(waypoints), _tuning)
	check(expected in "\n".join(errors), "expected '%s' in %s" % [expected, errors])
