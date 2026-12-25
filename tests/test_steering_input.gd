extends "res://tests/base_test.gd"
## Device priority, dead zones and held-pointer rules. Without the main scene
## the canvas is not transformed, so viewport and logical coordinates match.

const SteeringInput: GDScript = preload("res://scripts/steering_input.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const TUNING: Tuning = preload("res://scripts/chase_tuning.tres")
const CENTER: Vector2 = Vector2(200, 300)
const FAR_RIGHT: Vector2 = Vector2(400, 300)

var _steering: SteeringInput


func _ready() -> void:
	_steering = SteeringInput.new()
	_steering.tuning = TUNING
	add_child(_steering)


func _exit_tree() -> void:
	_send_key(KEY_W, false)
	_send_dpad(JOY_BUTTON_DPAD_LEFT, false)
	_send_stick(Vector2.ZERO)


func test_stick_dead_zone_is_radial_and_remapped() -> void:
	var zone: float = TUNING.stick_dead_zone
	_send_stick(Vector2.RIGHT * zone * 0.95)
	_check_steering(Vector2.ZERO, "inside the dead zone")
	# Each axis alone is inside the dead zone, but the vector is not.
	_send_stick(Vector2.ONE * zone * 0.9)
	check(_steering.get_steering(CENTER).length() > 0.0, "the dead zone should be radial")
	_send_stick(Vector2.DOWN * lerpf(zone, 1.0, 0.5))
	_check_steering(Vector2.DOWN * 0.5, "halfway past the dead zone")
	_send_stick(Vector2.ONE)
	_check_steering(Vector2.ONE.normalized(), "square corner is clamped to full strength")


func test_priority_is_digital_then_stick_then_pointer() -> void:
	_send_pointer(FAR_RIGHT, true)
	_check_steering(Vector2.RIGHT, "pointer alone")
	_send_stick(Vector2.DOWN)
	_check_steering(Vector2.DOWN, "stick over pointer")
	_send_dpad(JOY_BUTTON_DPAD_LEFT, true)
	_check_steering(Vector2.LEFT, "D-pad over stick")
	_send_dpad(JOY_BUTTON_DPAD_LEFT, false)
	_send_key(KEY_W, true)
	_check_steering(Vector2.UP, "keyboard over stick")
	_send_key(KEY_W, false)
	_check_steering(Vector2.DOWN, "stick resumes")
	_send_stick(Vector2.ZERO)
	_check_steering(Vector2.RIGHT, "held pointer resumes")


func test_pointer_resumes_toward_current_target() -> void:
	_send_pointer(FAR_RIGHT, true)
	_send_key(KEY_W, true)
	_move_pointer(CENTER + Vector2(0, 150))
	_check_steering(Vector2.UP, "keyboard overrides")
	_send_key(KEY_W, false)
	_check_steering(Vector2.DOWN, "resumes toward the moved pointer")


func test_pointer_strength_ramp() -> void:
	var near: float = TUNING.pointer_dead_zone
	var full: float = TUNING.pointer_full_distance
	_send_pointer(CENTER + Vector2(near, 0), true)
	_check_steering(Vector2.ZERO, "at the dead zone edge")
	_move_pointer(CENTER + Vector2((near + full) / 2.0, 0))
	_check_steering(Vector2.RIGHT * 0.5, "middle of the ramp")
	_move_pointer(CENTER + Vector2(full, 0))
	_check_steering(Vector2.RIGHT, "end of the ramp")


func test_pointer_target_is_clamped_to_legal_centers() -> void:
	var bounds: Rect2 = TUNING.center_bounds()
	var resting: Vector2 = Vector2(CENTER.x, bounds.end.y)
	_send_pointer(resting, true)
	_move_pointer(Vector2(CENTER.x, TUNING.logical_size.y - 1.0))
	check_eq(_steering.get_steering(resting), Vector2.ZERO, "pointer below the floor")
	_check_steering(Vector2.DOWN, "still steers toward the floor edge")


func test_pointer_arms_only_on_floor() -> void:
	_send_pointer(Vector2(TUNING.floor_rect.position.x - 5.0, 300), true)
	_check_steering(Vector2.ZERO, "press on the wall")
	_move_pointer(FAR_RIGHT)
	_check_steering(Vector2.ZERO, "dragging onto the floor does not arm")
	_send_pointer(FAR_RIGHT, false)
	_send_pointer(TUNING.couch_rect.get_center(), true)
	check(_steering.get_steering(CENTER).length() > 0.0, "press on furniture arms")


func test_pointer_release_stops_steering() -> void:
	_send_pointer(FAR_RIGHT, true)
	_send_pointer(FAR_RIGHT, false)
	_check_steering(Vector2.ZERO, "after release")


func test_pointer_leaving_frame_needs_fresh_press() -> void:
	_send_pointer(FAR_RIGHT, true)
	_move_pointer(Vector2(TUNING.logical_size.x + 1.0, 300))
	_check_steering(Vector2.ZERO, "outside the frame")
	_move_pointer(FAR_RIGHT)
	_check_steering(Vector2.ZERO, "back inside while still held")
	_send_pointer(FAR_RIGHT, false)
	_send_pointer(FAR_RIGHT, true)
	_check_steering(Vector2.RIGHT, "after a fresh press")


func test_pointer_is_discarded_on_pause_and_focus_loss() -> void:
	_send_pointer(FAR_RIGHT, true)
	get_tree().paused = true
	get_tree().paused = false
	_check_steering(Vector2.ZERO, "after a pause")
	_send_pointer(FAR_RIGHT, true)
	_steering.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check_steering(Vector2.ZERO, "after focus loss")


func test_pointer_is_discarded_when_the_mouse_leaves_the_window() -> void:
	_send_pointer(FAR_RIGHT, true)
	get_window().mouse_exited.emit()
	_check_steering(Vector2.ZERO, "after leaving the window")
	_move_pointer(FAR_RIGHT)
	_check_steering(Vector2.ZERO, "back inside while still held")
	_send_pointer(FAR_RIGHT, false)
	_send_pointer(FAR_RIGHT, true)
	_check_steering(Vector2.RIGHT, "after a fresh press")

	var discard: Callable = _steering.discard_pointer
	remove_child(_steering)
	check(not get_window().mouse_exited.is_connected(discard), "disconnected outside the tree")
	add_child(_steering)
	check(get_window().mouse_exited.is_connected(discard), "reconnected in the tree")


func test_ui_click_does_not_steer() -> void:
	var button: Button = Button.new()
	button.position = FAR_RIGHT - Vector2(50, 50)
	button.size = Vector2(100, 100)
	add_child(button)
	await get_tree().process_frame
	_send_pointer(FAR_RIGHT, true)
	_check_steering(Vector2.ZERO, "press on a button")
	_send_pointer(FAR_RIGHT, false)
	# A press that began on the floor still ends when released over the button.
	_send_pointer(CENTER + Vector2(0, 150), true)
	_check_steering(Vector2.DOWN, "press beside the button")
	_move_pointer(FAR_RIGHT)
	_check_steering(Vector2.RIGHT, "dragged over the button")
	_send_pointer(FAR_RIGHT, false)
	_check_steering(Vector2.ZERO, "released over the button")


func _check_steering(expected: Vector2, message: String) -> void:
	var actual: Vector2 = _steering.get_steering(CENTER)
	check(
		actual.distance_to(expected) < 0.001,
		"%s: expected %s, got %s" % [message, expected, actual]
	)


func _send_pointer(where: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = where
	event.global_position = where
	get_viewport().push_input(event, true)


func _move_pointer(where: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = where
	event.global_position = where
	get_viewport().push_input(event, true)


func _send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	_send_device_event(event)


func _send_dpad(button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	_send_device_event(event)


func _send_stick(stick: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = stick.x if axis == JOY_AXIS_LEFT_X else stick.y
		_send_device_event(event)


func _send_device_event(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
