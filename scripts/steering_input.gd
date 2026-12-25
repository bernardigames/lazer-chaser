extends Node
## Turns keyboard, gamepad and held-pointer input into one steering vector.
##
## Priority is keyboard/D-pad, then stick, then pointer. The devices share the
## move_* actions, so their bindings are read one device type at a time.

enum Device { NONE, KEYBOARD, GAMEPAD, MOUSE }

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const POINTER_ACTION: StringName = &"pointer_steer"
const DIRECTIONS: Dictionary[StringName, Vector2] = {
	&"move_left": Vector2.LEFT,
	&"move_right": Vector2.RIGHT,
	&"move_up": Vector2.UP,
	&"move_down": Vector2.DOWN,
}

@export var tuning: Tuning

var _pointer_armed: bool = false
## Latest pointer position in logical coordinates while armed.
var _pointer_position: Vector2


func _enter_tree() -> void:
	# Some window managers send no motion outside the window.
	get_window().mouse_exited.connect(discard_pointer)


func _exit_tree() -> void:
	get_window().mouse_exited.disconnect(discard_pointer)


# Releases and motion are read before the GUI can consume them, so an armed
# pointer cannot get stuck over a control.
func _input(event: InputEvent) -> void:
	if not _pointer_armed:
		return
	if event.is_action_released(POINTER_ACTION):
		discard_pointer()
	elif event is InputEventMouseMotion:
		_pointer_position = _to_logical((event as InputEventMouseMotion).position)
		if not Rect2(Vector2.ZERO, tuning.logical_size).has_point(_pointer_position):
			discard_pointer()


# Presses are read after the GUI, so clicks on controls never steer.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_action_pressed(POINTER_ACTION):
		var press: Vector2 = _to_logical((event as InputEventMouseButton).position)
		if tuning.floor_rect.has_point(press):
			_pointer_armed = true
			_pointer_position = press


func _notification(what: int) -> void:
	# The release may never arrive after either of these.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		discard_pointer()


## Stops pointer steering until the next fresh press on the floor.
func discard_pointer() -> void:
	_pointer_armed = false


## Returns the steering direction for Ozzie at `center`. Its length is the
## input strength, from 0 to 1.
func get_steering(center: Vector2) -> Vector2:
	var steering: Vector2 = _get_digital()
	if steering.is_zero_approx():
		steering = _get_stick()
	if steering.is_zero_approx():
		steering = _get_pointer(center)
	return steering


## Returns the device that get_steering() follows, or NONE. A held pointer
## counts even while Ozzie rests at its target.
func get_driving_device() -> Device:
	if not _get_digital().is_zero_approx():
		var has_keys: bool = not _get_digital(true).is_zero_approx()
		return Device.KEYBOARD if has_keys else Device.GAMEPAD
	if not _get_stick().is_zero_approx():
		return Device.GAMEPAD
	return Device.MOUSE if _pointer_armed else Device.NONE


func is_pointer_armed() -> bool:
	return _pointer_armed


## Latest pointer position in logical coordinates. Only kept up while armed.
func get_pointer_position() -> Vector2:
	return _pointer_position


## Returns the stick pushed furthest on any gamepad, without a dead zone.
func get_raw_stick() -> Vector2:
	var strongest: Vector2 = Vector2.ZERO
	for device: int in _get_gamepads():
		var raw: Vector2 = _get_raw_stick(device)
		if raw.length_squared() > strongest.length_squared():
			strongest = raw
	return strongest


## Direction of the held keys and, unless `keys_only`, D-pad buttons.
func _get_digital(keys_only: bool = false) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for action: StringName in DIRECTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			if keys_only and event is not InputEventKey:
				continue
			if _is_held(event):
				sum += DIRECTIONS[action]
				break
	return sum.normalized()


func _is_held(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: InputEventKey = event
		if key.physical_keycode != KEY_NONE:
			return Input.is_physical_key_pressed(key.physical_keycode)
		return Input.is_key_pressed(key.keycode)
	if event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event
		for device: int in _get_gamepads():
			if Input.is_joy_button_pressed(device, button.button_index):
				return true
	return false


func _get_stick() -> Vector2:
	var stick: Vector2 = get_raw_stick()
	var strength: float = inverse_lerp(tuning.stick_dead_zone, 1.0, stick.length())
	return stick.normalized() * clampf(strength, 0.0, 1.0)


func _get_raw_stick(device: int) -> Vector2:
	var raw: Vector2 = Vector2.ZERO
	for action: StringName in DIRECTIONS:
		var pull: float = 0.0
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				var motion: InputEventJoypadMotion = event
				var value: float = Input.get_joy_axis(device, motion.axis)
				pull = maxf(pull, value * signf(motion.axis_value))
		raw += DIRECTIONS[action] * pull
	return raw


func _get_gamepads() -> Array[int]:
	var devices: Array[int] = Input.get_connected_joypads()
	# Device 0 also receives synthetic events when no gamepad is connected.
	if not devices.has(0):
		devices.append(0)
	return devices


func _get_pointer(center: Vector2) -> Vector2:
	if not _pointer_armed:
		return Vector2.ZERO
	var bounds: Rect2 = tuning.center_bounds()
	var offset: Vector2 = _pointer_position.clamp(bounds.position, bounds.end) - center
	var strength: float = inverse_lerp(
		tuning.pointer_dead_zone, tuning.pointer_full_distance, offset.length()
	)
	return offset.normalized() * clampf(strength, 0.0, 1.0)


func _to_logical(viewport_position: Vector2) -> Vector2:
	return get_viewport().canvas_transform.affine_inverse() * viewport_position
