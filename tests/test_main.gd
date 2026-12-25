extends "res://tests/base_test.gd"
## Frame fitting, pointer coordinates and steering through the main scene.

const Main: GDScript = preload("res://scripts/main.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const Run: GDScript = preload("res://scripts/run.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const FRAME: Vector2 = Vector2(960, 540)


func test_fit_is_uniform_and_centered() -> void:
	# Each case is viewport size, scale and margin.
	var cases: Array[Array] = [
		[Vector2(1920, 1080), 2.0, Vector2.ZERO],
		[Vector2(960, 540), 1.0, Vector2.ZERO],
		[Vector2(1920, 1440), 2.0, Vector2(0, 180)],
		[Vector2(2560, 1080), 2.0, Vector2(320, 0)],
		[Vector2(480, 1000), 0.5, Vector2(0, 365)],
	]
	for case: Array in cases:
		var fit: Transform2D = Main.get_fit(case[0], FRAME)
		check_eq(fit.get_scale(), Vector2.ONE * float(case[1]), "scale at %s" % case[0])
		check_eq(fit.origin, case[2], "margin at %s" % case[0])
		var corner: Vector2 = fit.affine_inverse() * (Vector2(case[0]) - Vector2(case[2]))
		check(corner.is_equal_approx(FRAME), "inverse at %s gives %s" % [case[0], corner])


func test_viewport_uses_fit_and_restores_it() -> void:
	var viewport: Viewport = get_viewport()
	var main: Main = MAIN_SCENE.instantiate()
	add_child(main)
	var expected: Transform2D = Main.get_fit(viewport.get_visible_rect().size, FRAME)
	check(expected.get_scale().x > 0.0, "the test viewport should have a size")
	check_eq(viewport.canvas_transform, expected, "canvas transform")
	check_eq((main.get_node("UI") as CanvasLayer).transform, expected, "UI transform")
	remove_child(main)
	main.free()
	check_eq(viewport.canvas_transform, Transform2D.IDENTITY, "transform after leaving")


func test_empty_window_keeps_the_last_fit() -> void:
	var main: Main = MAIN_SCENE.instantiate()
	add_child(main)
	# Closes the title, which would keep the clicks from the floor.
	(main.get_node("Run") as Run).start_run()
	var fit: Transform2D = Main.get_fit(Vector2(1920, 1080), FRAME)
	main._apply_fit(Vector2(1920, 1080))
	# Viewports in a test cannot shrink to nothing, so the size is passed in.
	for size: Vector2 in [Vector2.ZERO, Vector2(1920, 0), Vector2(0, 1080)]:
		main._apply_fit(size)
		check_eq(get_viewport().canvas_transform, fit, "canvas transform at %s" % size)
		check_eq((main.get_node("UI") as CanvasLayer).transform, fit, "UI at %s" % size)
		# Logs an engine error if the canvas transform has no inverse.
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(400, 800)
		get_viewport().push_input(press, true)
	main._apply_fit(FRAME)
	check_eq(get_viewport().canvas_transform, Main.get_fit(FRAME, FRAME), "fit after restoring")


func test_pointer_steers_through_letterboxed_frame() -> void:
	var main: Main = MAIN_SCENE.instantiate()
	add_child(main)
	(main.get_node("Run") as Run).start_run()
	# As in a 4:3 window, whatever size the test window has.
	var fit: Transform2D = Main.get_fit(Vector2(1920, 1440), FRAME)
	get_viewport().canvas_transform = fit
	var ozzie: Ozzie = main.get_node("Ozzie")
	var target: Vector2 = Vector2(250, 420)

	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = fit * target
	get_viewport().push_input(press, true)
	for tick: int in 150:
		await get_tree().physics_frame

	var distance: float = ozzie.position.distance_to(target)
	check(distance < 10.0, "Ozzie stopped %.1f px from the pointer target" % distance)
	check(ozzie.velocity.length() < 5.0, "Ozzie should have settled")
