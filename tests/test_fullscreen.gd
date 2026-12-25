extends "res://tests/base_test.gd"
## The F key, sent through the real main scene to a pretend window.

const FullscreenToggle: GDScript = preload("res://scripts/fullscreen_toggle.gd")

const WINDOWED: int = DisplayServer.WINDOW_MODE_WINDOWED
const MAXIMIZED: int = DisplayServer.WINDOW_MODE_MAXIMIZED
const FULLSCREEN: int = DisplayServer.WINDOW_MODE_FULLSCREEN
const EXCLUSIVE: int = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


class PretendWindow:
	extends "res://scripts/fullscreen_toggle.gd"

	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED
	var changes: int = 0

	func _get_mode() -> DisplayServer.WindowMode:
		return mode

	func _set_mode(next: DisplayServer.WindowMode) -> void:
		mode = next
		changes += 1


## Swaps the script on the scene's own node, which keeps its place and settings.
func _pretend(main: Main) -> PretendWindow:
	var node: Node = main.get_node("FullscreenToggle")
	node.set_script(PretendWindow)
	return node as PretendWindow


func _event(pressed: bool = true) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_F
	event.keycode = KEY_F
	event.pressed = pressed
	return event


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap() -> void:
	_send(_event())
	_send(_event(false))


func test_returns_to_the_mode_it_came_from() -> void:
	var window: PretendWindow = _pretend(boot_game())
	for before: int in [WINDOWED, MAXIMIZED, WINDOWED]:
		window.mode = before as DisplayServer.WindowMode
		_tap()
		check_eq(int(window.mode), FULLSCREEN, "fullscreen from %d" % before)
		_tap()
		check_eq(int(window.mode), before, "back to %d" % before)


func test_leaves_a_fullscreen_it_did_not_start() -> void:
	for started: int in [FULLSCREEN, EXCLUSIVE]:
		var window: PretendWindow = PretendWindow.new()
		add_child(window)
		window.mode = started as DisplayServer.WindowMode
		window.toggle()
		check_eq(int(window.mode), WINDOWED, "windowed from %d" % started)


func test_ignores_repeats_releases_shortcuts_and_other_keys() -> void:
	var window: PretendWindow = _pretend(boot_game())
	_send(_event())
	for repeat: int in 5:
		var echo: InputEventKey = _event()
		echo.echo = true
		_send(echo)
	_send(_event(false))
	check_eq(window.changes, 1, "holding F switches once")
	for modifier: StringName in [&"ctrl_pressed", &"alt_pressed", &"meta_pressed"]:
		var shortcut: InputEventKey = _event()
		shortcut.set(modifier, true)
		_send(shortcut)
		_send(_event(false))
		check_eq(window.changes, 1, "%s + F is left alone" % modifier)
	var other: InputEventKey = _event()
	other.physical_keycode = KEY_G
	other.keycode = KEY_G
	_send(other)
	other = other.duplicate()
	other.pressed = false
	_send(other)
	check_eq(window.changes, 1, "G does nothing")
	var ducking: InputEventKey = _event()
	ducking.shift_pressed = true
	_send(ducking)
	_send(_event(false))
	check_eq(window.changes, 2, "works while Shift ducks")


func test_stays_off_when_the_page_handles_the_key() -> void:
	var window: PretendWindow = _pretend(boot_game())
	check(window.enabled, "on for desktop")
	window.enabled = false
	_tap()
	check_eq(window.changes, 0, "no second switch in a browser")


func test_works_on_every_screen_and_changes_nothing_else() -> void:
	var main: Main = boot_game()
	var window: PretendWindow = _pretend(main)
	main.read_input = true
	await steps(2)
	_tap()
	check_eq(window.changes, 1, "title")
	check_eq(main.state, Main.State.READY, "does not start a run")

	main.press_jump()
	while main.state != Main.State.PLAYING:
		await steps(1)
	_tap()
	check_eq(window.changes, 2, "playing")
	check(not get_tree().paused, "does not pause")

	main.set_paused(true)
	_tap()
	check_eq(window.changes, 3, "paused")
	check(get_tree().paused and main.hud._pause.visible, "stays paused")
	main.set_paused(false)

	main.time_left = 0.05
	while main.state != Main.State.FINISHING:
		await steps(1)
	_tap()
	check_eq(window.changes, 4, "finish")
	while main.state != Main.State.RECAP:
		await steps(1)
	await seconds(1.0)
	_tap()
	check_eq(window.changes, 5, "recap")
	check_eq(main.state, Main.State.RECAP, "does not retry")
