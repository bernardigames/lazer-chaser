extends "res://tests/base_test.gd"
## Tricks are read from how Ozzie really moves, on the real furniture.

const Family: Dictionary = RoomLayout.Family


func _record(main: Main) -> Array[String]:
	var seen: Array[String] = []
	main.tricks.trick.connect(
		func(_family: int, label: String, id: StringName) -> void: seen.append("%s@%s" % [label, id])
	)
	return seen


## Runs with scripted jumps ([seconds, ...]) while the tracker watches.
func _drive(main: Main, direction: Vector3, time: float, jumps: Array = []) -> void:
	main.ozzie.move_input = direction
	for tick: int in roundi(time * 60.0):
		for jump: float in jumps:
			if tick == roundi(jump * 60.0):
				main.ozzie.press_jump()
		await steps(1)
		main.tricks.tick(1.0 / 60.0)
	main.ozzie.move_input = Vector3.ZERO


func test_under_pays_once_per_pass_and_rearms() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.9), Vector3.BACK)
	var seen: Array[String] = _record(main)
	await _drive(main, Vector3.BACK, 0.75)
	check_eq(seen, ["Under the Table!@coffee_table"] as Array[String], "one award")
	await _drive(main, Vector3.FORWARD, 0.8)
	check_eq(seen.size(), 1, "straight back does not farm it")
	place(main, Vector3(1.6, 0, 1.6), Vector3.BACK)
	await _drive(main, Vector3.ZERO, 2.2)
	place(main, Vector3(-2, 0, -1.9), Vector3.BACK)
	await _drive(main, Vector3.BACK, 0.75)
	check_eq(seen.size(), 2, "rearmed after two seconds away")


func test_turning_back_inside_a_tunnel_pays_nothing() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.4), Vector3.BACK)
	var seen: Array[String] = _record(main)
	await _drive(main, Vector3.BACK, 0.35)
	check(main.ozzie.is_low, "went in")
	await _drive(main, Vector3.FORWARD, 0.6)
	check_eq(seen.size(), 0, "came out the same side")


func test_dining_dash_pays_each_piece() -> void:
	var main: Main = await boot_sandbox(Vector3(3.6, 0, -3.1), Vector3.BACK)
	var seen: Array[String] = _record(main)
	await _drive(main, Vector3.BACK, 1.5)
	check_eq(seen.size(), 3, "chair, table, chair: %s" % str(seen))
	check(seen[0].begins_with("Chair Dash!"), "chair label")


func test_over_table_and_landing_on_the_couch() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.95), Vector3.BACK)
	var seen: Array[String] = _record(main)
	await _drive(main, Vector3.BACK, 0.8, [0.12])
	check_eq(seen, ["Table Hop!@coffee_table"] as Array[String], "over the coffee table")
	seen.clear()
	place(main, Vector3(-2, 0, -0.95), Vector3.FORWARD)
	await _drive(main, Vector3.FORWARD, 0.6, [0.12])
	check_eq(seen.size(), 1, "one flight, one award: %s" % str(seen))
	check(seen[0].ends_with("@couch"), "couch")


func test_blanket_bounce_label() -> void:
	var main: Main = await boot_sandbox(Vector3(-1.9, 0, 2.6), Vector3.LEFT)
	var seen: Array[String] = _record(main)
	await _drive(main, Vector3.LEFT, 0.7)
	check_eq(seen, ["Blanket Bounce!@blanket"] as Array[String], "bounce")


func test_around_needs_a_skid_and_a_sweep() -> void:
	var main: Main = await boot_sandbox(Vector3(0.0, 0, -1.9), Vector3.RIGHT)
	var seen: Array[String] = _record(main)
	# Up the east side, then a sharp left behind the bag.
	place(main, Vector3(1.2, 0, -1.4), Vector3.FORWARD)
	await _drive(main, Vector3.FORWARD, 0.52)
	check_eq(seen.size(), 0, "a straight pass is not a drift")
	await _drive(main, Vector3.LEFT, 0.5)
	check_eq(seen, ["Tight Drift!@tote"] as Array[String], "skid around the tote")


func test_walking_on_top_without_a_jump_pays_nothing() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0.46, -2.9), Vector3.BACK)
	var seen: Array[String] = _record(main)
	await _drive(main, Vector3.BACK, 0.5)
	check_eq(seen.size(), 0, "stepping off the couch is free")
