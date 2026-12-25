extends Node
## Tracks which device the player used last, for the input glyphs. This is
## independent of which device steers (GDD §4).
##
## Key and button presses are ordered as they arrive. Stick and pointer motion
## is measured over a whole tick, so it ties with the latest press of that tick.
## Processes while the tree is paused, since the panels show glyphs too.

signal device_changed(device: SteeringInput.Device)

const SteeringInput: GDScript = preload("res://scripts/steering_input.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const MAPPED_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down",
	&"action_primary", &"action_secondary", &"pause",
]
## Decides ties that the steering device is not part of.
const TIE_ORDER: Array[SteeringInput.Device] = [
	SteeringInput.Device.KEYBOARD, SteeringInput.Device.GAMEPAD, SteeringInput.Device.MOUSE,
]
const WHEEL_BUTTONS: Array[MouseButton] = [
	MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
	MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT,
]

@export var tuning: Tuning
@export var steering: SteeringInput

var device: SteeringInput.Device = SteeringInput.Device.KEYBOARD

## Device of the latest press since the last tick.
var _pressed_device: SteeringInput.Device = SteeringInput.Device.NONE
var _last_stick: Vector2 = Vector2.ZERO
var _was_pointer_armed: bool = false
var _last_pointer: Vector2


# Read before the GUI, so presses on panels count too.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.pressed and not WHEEL_BUTTONS.has(click.button_index):
			_pressed_device = SteeringInput.Device.MOUSE
	elif event is InputEventKey and _is_mapped_press(event):
		_pressed_device = SteeringInput.Device.KEYBOARD
	elif event is InputEventJoypadButton and _is_mapped_press(event):
		_pressed_device = SteeringInput.Device.GAMEPAD


func _physics_process(_delta: float) -> void:
	var used: Array[SteeringInput.Device] = []
	if _pressed_device != SteeringInput.Device.NONE:
		used.append(_pressed_device)
	_pressed_device = SteeringInput.Device.NONE
	if _has_stick_moved():
		used.append(SteeringInput.Device.GAMEPAD)
	if _has_pointer_moved():
		used.append(SteeringInput.Device.MOUSE)
	if used.is_empty():
		return

	var latest: SteeringInput.Device = steering.get_driving_device()
	if not used.has(latest):
		for candidate: SteeringInput.Device in TIE_ORDER:
			if used.has(candidate):
				latest = candidate
				break
	if latest != device:
		device = latest
		device_changed.emit(device)


func _is_mapped_press(event: InputEvent) -> bool:
	for action: StringName in MAPPED_ACTIONS:
		if event.is_action_pressed(action):
			return true
	return false


func _has_stick_moved() -> bool:
	var stick: Vector2 = steering.get_raw_stick()
	var previous: Vector2 = _last_stick
	_last_stick = stick
	if stick.length() <= tuning.stick_dead_zone:
		return false
	return (
		previous.length() <= tuning.stick_dead_zone
		or stick.distance_to(previous) >= tuning.stick_switch_change
	)


func _has_pointer_moved() -> bool:
	var was_armed: bool = _was_pointer_armed
	var previous: Vector2 = _last_pointer
	_was_pointer_armed = steering.is_pointer_armed()
	_last_pointer = steering.get_pointer_position()
	return (
		was_armed
		and _was_pointer_armed
		and _last_pointer.distance_to(previous) >= tuning.pointer_switch_distance
	)
