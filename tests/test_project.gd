extends "res://tests/base_test.gd"
## Smoke tests for the project scaffold: main scene and input map.


func test_main_scene_shows_title() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	# The editor may store the path as a uid:// reference.
	check_eq(ResourceUID.ensure_path(path), "res://scenes/main.tscn", "main scene path")
	var main: Node = (load(path) as PackedScene).instantiate()
	add_child(main)
	var title: TextureRect = main.get_node("UI/Panels").get_node("%Title")
	check_eq(title.accessibility_name, "Lazer Chaser", "title text")
	check(title.texture != null, "title should show the logo")
	check(title.is_visible_in_tree(), "title should be visible")


func test_keyboard_bindings() -> void:
	var bindings: Dictionary[StringName, Array] = {
		&"move_left": [KEY_A, KEY_LEFT],
		&"move_right": [KEY_D, KEY_RIGHT],
		&"move_up": [KEY_W, KEY_UP],
		&"move_down": [KEY_S, KEY_DOWN],
		&"action_primary": [KEY_SPACE],
		&"action_secondary": [KEY_SHIFT],
		&"pause": [KEY_ESCAPE],
	}
	for action: StringName in bindings:
		for key: Key in bindings[action]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = key
			event.pressed = true
			_check_triggers_only(event, action, bindings.keys())


func test_gamepad_button_bindings() -> void:
	var bindings: Dictionary[StringName, JoyButton] = {
		&"move_left": JOY_BUTTON_DPAD_LEFT,
		&"move_right": JOY_BUTTON_DPAD_RIGHT,
		&"move_up": JOY_BUTTON_DPAD_UP,
		&"move_down": JOY_BUTTON_DPAD_DOWN,
		&"action_primary": JOY_BUTTON_A,
		&"action_secondary": JOY_BUTTON_X,
		&"pause": JOY_BUTTON_START,
	}
	for action: StringName in bindings:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = bindings[action]
		event.pressed = true
		_check_triggers_only(event, action, bindings.keys())


func test_left_mouse_steers() -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	_check_triggers_only(
		event, &"pointer_steer", [&"pointer_steer", &"action_primary", &"action_secondary"]
	)


func test_left_stick_bindings() -> void:
	var bindings: Dictionary[StringName, Vector2] = {
		&"move_left": Vector2.LEFT,
		&"move_right": Vector2.RIGHT,
		&"move_up": Vector2.UP,
		&"move_down": Vector2.DOWN,
	}
	for action: StringName in bindings:
		var direction: Vector2 = bindings[action]
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X if direction.x != 0.0 else JOY_AXIS_LEFT_Y
		event.axis_value = direction.x + direction.y
		_check_triggers_only(event, action, bindings.keys())


func _check_triggers_only(event: InputEvent, expected: StringName, actions: Array) -> void:
	for action: StringName in actions:
		check_eq(
			event.is_action_pressed(action),
			action == expected,
			"'%s' triggers %s" % [event.as_text(), action]
		)


func test_branding_settings() -> void:
	for setting: String in ["config/icon", "boot_splash/image"]:
		var path: String = ProjectSettings.get_setting("application/%s" % setting)
		check(path.begins_with("res://assets/art/branding/"), "%s uses the branding" % setting)
		check(FileAccess.file_exists(path), "%s exists" % path)
	# The splash, the letterbox and the HUD strip are one surface.
	var splash: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	check_eq(splash.to_html(false), "28222a", "splash background")
	check_eq(RenderingServer.get_default_clear_color().to_html(false), "28222a", "letterbox")
