extends "res://tests/base_test.gd"
## Ozzie's movement and collision in the real room, driven by synthetic device
## input. Expectations come from the tuning resource, so re-tuning speeds does
## not break them.

const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const OZZIE_SCENE: PackedScene = preload("res://scenes/ozzie.tscn")
const ROOM_SCENE: PackedScene = preload("res://scenes/room.tscn")
const TICK: float = 1.0 / 60.0
## Slack for the physics server's safe margin.
const CONTACT_SLACK: float = 0.2
## Open floor southwest of the couch, with a long run to the east.
const OPEN_FLOOR: Vector2 = Vector2(80, 420)

var _ozzie: Ozzie
var _tuning: Tuning
var _held_keys: Array[Key] = []


func _exit_tree() -> void:
	_release_all()


func test_starts_as_designed() -> void:
	await _set_up_room()
	check_eq(Engine.physics_ticks_per_second, 60, "physics rate")
	check_eq(_ozzie.position, _tuning.start_position, "start position")
	check_eq(_ozzie.facing, _tuning.start_facing, "start facing")
	check_eq(_ozzie.velocity, Vector2.ZERO, "start velocity")


func test_facing_can_be_set_before_entering_the_tree() -> void:
	var ozzie: Ozzie = OZZIE_SCENE.instantiate()
	ozzie.facing = Vector2.UP
	check_eq(ozzie.facing, Vector2.UP, "facing outside the tree")
	var tuning: Tuning = ozzie.tuning.duplicate()
	tuning.start_facing = Vector2.DOWN
	ozzie.tuning = tuning
	add_child(ozzie)
	var visual: Node2D = ozzie.get_node("Visual")
	check_eq(ozzie.facing, Vector2.DOWN, "entering the tree applies the start facing")
	check(is_equal_approx(visual.rotation, PI / 2.0), "the visual is rotated on ready")


func test_reaches_top_speed_on_time() -> void:
	await _set_up_room()
	_place(OPEN_FLOOR)
	var ticks: int = _ticks_for(_tuning.run_speed, _tuning.run_acceleration)
	_hold(KEY_D)
	_step(ticks - 1)
	check(_ozzie.velocity.x < _tuning.run_speed, "should still accelerate before the last tick")
	_step(1)
	_check_near(_ozzie.velocity.x, _tuning.run_speed, "speed after %d ticks" % ticks)
	_step(10)
	_check_near(_ozzie.velocity.x, _tuning.run_speed, "speed should hold")


func test_coasts_to_a_stop_and_keeps_facing() -> void:
	await _set_up_room()
	_place(OPEN_FLOOR, Vector2(_tuning.run_speed, 0))
	var ticks: int = _ticks_for(_tuning.run_speed, _tuning.coast_deceleration)
	_step(ticks - 1)
	check(_ozzie.velocity.x > 0.0, "should still coast before the last tick")
	_step(1)
	check_eq(_ozzie.velocity, Vector2.ZERO, "velocity after %d ticks" % ticks)
	check_eq(_ozzie.facing, Vector2.RIGHT, "facing at rest")


func test_brake_limits_speed() -> void:
	await _set_up_room()
	_place(OPEN_FLOOR, Vector2(_tuning.run_speed, 0))
	_hold(KEY_D)
	_hold(KEY_SHIFT)
	_step(1)
	var expected: float = maxf(
		_tuning.brake_speed, _tuning.run_speed - _tuning.brake_acceleration * TICK
	)
	_check_near(_ozzie.velocity.x, expected, "speed after one braking tick")
	_step(_ticks_for(_tuning.run_speed - _tuning.brake_speed, _tuning.brake_acceleration))
	_check_near(_ozzie.velocity.x, _tuning.brake_speed, "braked top speed")


func test_brake_without_direction_stops_faster() -> void:
	await _set_up_room()
	_place(OPEN_FLOOR, Vector2(_tuning.run_speed, 0))
	_hold(KEY_SHIFT)
	_step(_ticks_for(_tuning.run_speed, _tuning.brake_acceleration))
	check_eq(_ozzie.velocity, Vector2.ZERO, "velocity after braking")


func test_diagonal_is_normalized() -> void:
	await _set_up_room()
	_place(Vector2(80, 200))
	_hold(KEY_D)
	_hold(KEY_S)
	_step(_ticks_for(_tuning.run_speed, _tuning.run_acceleration))
	_check_near(_ozzie.velocity.length(), _tuning.run_speed, "diagonal speed")
	_check_near(_ozzie.velocity.x, _ozzie.velocity.y, "diagonal components")
	_check_near(_ozzie.facing.angle(), PI / 4.0, "diagonal facing")


func test_facing_needs_minimum_speed() -> void:
	await _set_up_room()
	# Coasting removes one tick of deceleration before facing is evaluated.
	var lost: float = _tuning.coast_deceleration * TICK
	_place(OPEN_FLOOR, Vector2(0, -(_tuning.facing_min_speed - 1.0 + lost)))
	_step(1)
	check_eq(_ozzie.facing, Vector2.RIGHT, "facing below the threshold")
	_place(OPEN_FLOOR, Vector2(0, -(_tuning.facing_min_speed + 1.0 + lost)))
	_step(1)
	check(_ozzie.facing.is_equal_approx(Vector2.UP), "facing above the threshold")


func test_slides_along_couch_front() -> void:
	await _set_up_room()
	var contact_y: float = _tuning.couch_rect.end.y + _tuning.collision_radius
	_place(Vector2(_tuning.couch_rect.position.x + 20.0, contact_y + 4.0))
	_hold(KEY_D)
	_hold(KEY_W)
	_step(40)
	_check_contact(_ozzie.position.y, contact_y, "distance from the couch front")
	_check_slide(_ozzie.velocity.x, _ozzie.velocity.y, "couch front")


func test_slides_along_ottoman_side() -> void:
	await _set_up_room()
	var contact_x: float = _tuning.ottoman_rect.position.x - _tuning.collision_radius
	_place(Vector2(contact_x - 2.0, _tuning.ottoman_rect.position.y))
	_hold(KEY_D)
	_hold(KEY_S)
	_step(16)
	_check_contact(_ozzie.position.x, contact_x, "distance from the ottoman")
	_check_slide(_ozzie.velocity.y, _ozzie.velocity.x, "ottoman side")


func test_head_on_contact_stops() -> void:
	await _set_up_room()
	var ottoman: Rect2 = _tuning.ottoman_rect
	_place(Vector2(ottoman.position.x - 60.0, ottoman.get_center().y))
	_hold(KEY_D)
	_step(60)
	_check_contact(
		_ozzie.position.x, ottoman.position.x - _tuning.collision_radius, "ottoman contact"
	)
	_check_near(_ozzie.position.y, ottoman.get_center().y, "no sideways drift")
	check(_ozzie.velocity.length() < 0.01, "velocity into the ottoman should be removed")
	check_eq(_ozzie.facing, Vector2.RIGHT, "facing while blocked")


func test_shallow_push_still_slides() -> void:
	await _set_up_room()
	# move_and_slide() would stop dead this close to head-on.
	_place(Vector2(200, 480))
	_push_stick(Vector2.DOWN.rotated(deg_to_rad(-8.0)))
	_step(60)
	check(_ozzie.position.x > 205.0, "a push 8 degrees off head-on should slide")


func test_cannot_leave_floor() -> void:
	await _set_up_room()
	var bounds: Rect2 = _tuning.center_bounds().grow(CONTACT_SLACK)
	var reachable: Rect2 = _tuning.center_bounds().grow(-CONTACT_SLACK)
	# Long enough to cross the whole floor diagonally at any tuned speed.
	var ticks: int = ceili(2.0 * bounds.size.x / (_tuning.run_speed * TICK))
	var directions: Array[Array] = [
		[KEY_A], [KEY_D], [KEY_W], [KEY_S],
		[KEY_A, KEY_W], [KEY_D, KEY_W], [KEY_A, KEY_S], [KEY_D, KEY_S],
	]
	for keys: Array in directions:
		_place(OPEN_FLOOR)
		for key: Key in keys:
			_hold(key)
		var stayed: bool = true
		for tick: int in ticks:
			_step(1)
			stayed = stayed and bounds.has_point(_ozzie.position)
		check(stayed, "left the floor with keys %s" % [keys])
		check(not reachable.has_point(_ozzie.position), "never reached a wall with keys %s" % [keys])
		_release_all()


func test_random_steering_never_enters_solids() -> void:
	await _set_up_room()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var bounds: Rect2 = _tuning.center_bounds().grow(CONTACT_SLACK)
	var clearance: float = _tuning.collision_radius - CONTACT_SLACK
	var worst: float = INF
	var stayed: bool = true
	for run: int in 150:
		_push_stick(Vector2.from_angle(random.randf_range(0.0, TAU)))
		for tick: int in 40:
			_step(1)
			stayed = stayed and bounds.has_point(_ozzie.position)
			for rect: Rect2 in _tuning.obstacle_rects():
				var nearest: Vector2 = _ozzie.position.clamp(rect.position, rect.end)
				worst = minf(worst, _ozzie.position.distance_to(nearest))
	check(stayed, "left the floor")
	check(worst >= clearance, "center came within %.3f px of furniture" % worst)
	check(worst < _tuning.collision_radius + 1.0, "the run should have touched furniture")


func test_cannot_pass_behind_couch() -> void:
	await _set_up_room()
	var couch: Rect2 = _tuning.couch_rect
	var radius: float = _tuning.collision_radius
	check_eq(couch.position.y, _tuning.floor_rect.position.y, "couch back meets the top wall")

	_place(Vector2(couch.position.x - 60.0, _tuning.floor_rect.position.y + radius + 1.0))
	_hold(KEY_D)
	_hold(KEY_W)
	_step(120)
	check(_ozzie.position.x <= couch.position.x - radius + CONTACT_SLACK, "passed from the west")

	_release_all()
	_place(Vector2(couch.end.x + 60.0, _tuning.floor_rect.position.y + radius + 1.0))
	_hold(KEY_A)
	_hold(KEY_W)
	_step(120)
	check(_ozzie.position.x >= couch.end.x + radius - CONTACT_SLACK, "passed from the east")


func _set_up_room() -> void:
	add_child(ROOM_SCENE.instantiate())
	_ozzie = OZZIE_SCENE.instantiate()
	add_child(_ozzie)
	_tuning = _ozzie.tuning
	# Ticks are stepped by hand, which is exact and faster than real time.
	_ozzie.set_physics_process(false)
	# Let the physics server register the new bodies.
	await get_tree().physics_frame
	await get_tree().physics_frame


func _place(where: Vector2, moving: Vector2 = Vector2.ZERO) -> void:
	_ozzie.position = where
	_ozzie.velocity = moving
	_ozzie.facing = Vector2.RIGHT


func _step(ticks: int) -> void:
	for tick: int in ticks:
		_ozzie._physics_process(TICK)


func _ticks_for(speed_change: float, rate: float) -> int:
	return ceili(speed_change / (rate * TICK) - 0.0001)


func _hold(key: Key) -> void:
	_held_keys.append(key)
	_send_key(key, true)


func _release_all() -> void:
	for key: Key in _held_keys:
		_send_key(key, false)
	_held_keys.clear()
	_push_stick(Vector2.ZERO)


func _send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _push_stick(stick: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = stick.x if axis == JOY_AXIS_LEFT_X else stick.y
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check_near(actual: float, expected: float, message: String) -> void:
	check(absf(actual - expected) < 0.01, "%s: expected %f, got %f" % [message, expected, actual])


func _check_contact(actual: float, expected: float, message: String) -> void:
	check(
		absf(actual - expected) <= CONTACT_SLACK,
		"%s: expected %f, got %f" % [message, expected, actual]
	)


# The velocity along the surface keeps building while the part into it is
# removed on every tick.
func _check_slide(along: float, into: float, surface: String) -> void:
	check(absf(into) < 0.5, "%s: velocity into the surface is %f" % [surface, into])
	check(
		along > _tuning.run_speed * 0.5 and along <= _tuning.run_speed + 0.01,
		"%s: velocity along the surface is %f" % [surface, along]
	)
