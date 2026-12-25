extends "res://tests/base_test.gd"
## What the browser build changes: the Compatibility look, furniture that fades
## without per-mesh transparency, click to start and the export settings.

const CompatLook: GDScript = preload("res://scripts/compat_look.gd")
const SeeThrough: GDScript = preload("res://scripts/see_through.gd")
const SunlightScene: PackedScene = preload("res://scenes/sunlight.tscn")


func _click(pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(900, 700)
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _box(material: Material) -> MeshInstance3D:
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	(box.mesh as BoxMesh).material = material
	add_child(box)
	return box


func test_compatibility_light_leaves_the_desktop_look_alone() -> void:
	var sunlight: Node3D = SunlightScene.instantiate()
	add_child(sunlight)
	var world: WorldEnvironment = sunlight.get_node("WorldEnvironment")
	var desktop: Environment = world.environment
	check_near(desktop.tonemap_exposure, 1.18, 0.001, "desktop exposure")
	check(desktop.ssao_enabled, "desktop SSAO")
	check_near((sunlight.get_node("Sun") as Light3D).light_energy, 1.35, 0.001, "desktop sun")
	CompatLook.light_room(sunlight)
	check(world.environment != desktop, "changes a copy")
	check_near(desktop.tonemap_exposure, 1.18, 0.001, "shared environment untouched")
	check(not world.environment.ssao_enabled, "no SSAO outlines")
	check((sunlight.get_node("Sun") as Light3D).light_energy < 0.6, "softer sun")


func test_material_fade_swaps_and_restores() -> void:
	var shared: StandardMaterial3D = StandardMaterial3D.new()
	shared.albedo_color = Color(0.4, 0.5, 0.6, 1.0)
	var plain: MeshInstance3D = _box(shared)
	var covered: MeshInstance3D = _box(null)
	covered.material_override = shared
	var bystander: MeshInstance3D = _box(shared)
	var fade: SeeThrough = SeeThrough.new()
	fade.by_material = true
	fade.add(plain)
	fade.add(covered)
	fade.set_transparency(0.75)
	var clear: BaseMaterial3D = plain.get_active_material(0)
	check_near(clear.albedo_color.a, 0.25, 0.001, "faded")
	check_eq(clear.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "blends")
	check(covered.material_override == clear, "material_override fades too")
	check((plain.get_child(0) as MeshInstance3D).visible, "still casts a shadow")
	check(bystander.get_active_material(0) == shared, "same material elsewhere stays solid")
	check_near(shared.albedo_color.a, 1.0, 0.0, "source material untouched")
	fade.set_transparency(0.0)
	check(plain.get_surface_override_material(0) == null, "surface restored")
	check(covered.material_override == shared, "material_override restored")
	check(not (plain.get_child(0) as MeshInstance3D).visible, "one shadow when solid")


func test_every_fading_part_has_a_material_to_fade() -> void:
	var main: Main = boot_game()
	await steps(2)
	for item: RoomLayout.Furniture in main.room.furniture:
		var art: Node3D = main.room._art[item.id]
		for mesh: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
			for surface: int in mesh.mesh.get_surface_count():
				check(
					mesh.get_active_material(surface) is BaseMaterial3D,
					"%s/%s can fade" % [item.id, mesh.name]
				)


func test_dense_browser_screens_draw_3d_smaller() -> void:
	check_near(CompatLook.web_scale_3d(900.0), 1.0, 0.0, "900 rows")
	check_near(CompatLook.web_scale_3d(1440.0), 1.0, 0.0, "1440 rows")
	check_near(CompatLook.web_scale_3d(2160.0), 0.667, 0.001, "4K")
	check_near(CompatLook.web_scale_3d(0.0), 1.0, 0.0, "minimized")


func test_click_starts_only_in_the_browser() -> void:
	var main: Main = boot_game()
	main.read_input = true
	await steps(2)
	_click(true)
	_click(false)
	await steps(2)
	check_eq(main.state, Main.State.READY, "desktop waits for Space")
	main.click_starts = true
	_click(true)
	_click(false)
	await steps(2)
	check(main.state != Main.State.READY, "browser click starts")


func test_leaving_the_page_pauses_and_mutes() -> void:
	var main: Main = boot_game()
	await steps(2)
	main.set_page_away(true)
	check(AudioServer.is_bus_mute(0), "muted on the title")
	check(not get_tree().paused, "nothing to pause on the title")
	main.set_page_away(false)
	check(not AudioServer.is_bus_mute(0), "sound returns")
	main.press_jump()
	await steps(20)
	main.set_page_away(true)
	check(get_tree().paused and AudioServer.is_bus_mute(0), "pauses a chase")
	main.set_page_away(false)
	check(get_tree().paused, "waits for the player")
	check(not AudioServer.is_bus_mute(0), "sound returns with the player")
	main.set_paused(false)


func test_pause_key_opens_and_closes_the_card() -> void:
	var main: Main = boot_game()
	main.press_jump()
	await steps(20)
	main.read_input = true
	for expected: bool in [true, false, true, false]:
		for pressed: bool in [true, false]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = KEY_ESCAPE
			event.keycode = KEY_ESCAPE
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		await get_tree().process_frame
		check_eq(get_tree().paused, expected, "paused")


func test_export_preset_suits_static_hosts() -> void:
	var presets: ConfigFile = ConfigFile.new()
	check_eq(presets.load("res://export_presets.cfg"), OK, "preset file")
	check_eq(presets.get_value("preset.0", "platform"), "Web", "platform")
	check_eq(
		presets.get_value("preset.0.options", "variant/thread_support"), false, "single-threaded"
	)
	var shell: String = presets.get_value("preset.0.options", "html/custom_html_shell")
	var page: String = FileAccess.get_file_as_string(shell)
	check(page.contains("DecompressionStream"), "shell unpacks")
	check(page.contains("requestFullscreen") and page.contains("'KeyF'"), "shell has the F key")
	check(
		"res://addons/web_build/plugin.cfg"
		in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()),
		"export packs the engine"
	)
