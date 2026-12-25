extends Node
## F switches between fullscreen and the window, on every screen and while
## paused. Browsers only allow this as a direct answer to a key press, so there
## addons/web_build/shell.html does the switching and this node stays off.

## A physical key, like the movement keys, so it works on any keyboard layout.
const KEY: Key = KEY_F
const WINDOWED_MODES: Array[DisplayServer.WindowMode] = [
	DisplayServer.WINDOW_MODE_WINDOWED,
	DisplayServer.WINDOW_MODE_MAXIMIZED,
]

var enabled: bool = not OS.has_feature("web")

## What leaving fullscreen goes back to.
var _windowed_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED


func _input(event: InputEvent) -> void:
	if enabled and is_toggle(event):
		get_viewport().set_input_as_handled()
		toggle()


## Shift is allowed: it ducks, so it may well be held down.
static func is_toggle(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or key.physical_keycode != KEY:
		return false
	return not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed)


func toggle() -> void:
	var mode: DisplayServer.WindowMode = _get_mode()
	if mode in [
		DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	]:
		_set_mode(_windowed_mode)
		return
	if mode in WINDOWED_MODES:
		_windowed_mode = mode
	_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## Tests replace these two, because a headless run has no window.
func _get_mode() -> DisplayServer.WindowMode:
	return DisplayServer.window_get_mode()


func _set_mode(mode: DisplayServer.WindowMode) -> void:
	DisplayServer.window_set_mode(mode)
