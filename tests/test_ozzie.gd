extends "res://tests/base_test.gd"
## Movement feel and Over / Under / Around clearance on the real colliders.

const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const OPEN_FLOOR: Vector3 = Vector3(1.6, 0.0, 1.6)


## Runs along `direction` and returns [end position, slowest speed after
## 0.3 s, was low, peak height, seconds].
func _run(main: Main, direction: Vector3, time: float) -> Dictionary:
	var ozzie: Ozzie = main.ozzie
	var result: Dictionary = {"slowest": INF, "low": false, "peak": ozzie.global_position.y}
	ozzie.move_input = direction.normalized()
	for tick: int in roundi(time * 60.0):
		await steps(1)
		if tick > 18:
			result["slowest"] = minf(result["slowest"], ozzie.horizontal_speed())
		result["low"] = result["low"] or ozzie.is_low
		result["peak"] = maxf(result["peak"], ozzie.global_position.y)
	ozzie.move_input = Vector3.ZERO
	result["end"] = ozzie.global_position
	return result


func test_reaches_full_speed_and_stops_quickly() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 3.8))
	main.ozzie.move_input = Vector3.FORWARD
	await seconds(0.2)
	check_near(main.ozzie.horizontal_speed(), 4.5, 0.05, "full speed in 0.2 s")
	main.ozzie.move_input = Vector3.ZERO
	await seconds(0.22)
	check_near(main.ozzie.horizontal_speed(), 0.0, 0.05, "settled in about 0.2 s")


func test_analog_and_diagonal_input_are_normalized() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	main.ozzie.move_input = Vector3(1, 0, 1)
	await seconds(0.35)
	check_near(main.ozzie.horizontal_speed(), 4.5, 0.05, "diagonal is not faster")
	place(main, OPEN_FLOOR, Vector3.FORWARD)
	main.ozzie.move_input = Vector3(0, 0, -0.4)
	await seconds(0.4)
	check_near(main.ozzie.horizontal_speed(), 1.8, 0.1, "a light stick is a walk")


func test_steering_follows_the_camera() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	var up: Vector3 = main.camera.steer(Vector2(0, -1))
	var forward: Vector3 = -Basis(Vector3.UP, main.camera.YAW).z
	check(up.is_equal_approx(forward), "screen up runs away from the camera")
	check(main.camera.steer(Vector2(1, 1)).length() <= 1.0001, "clamped")


func test_jump_arc_matches_the_gdd() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	main.ozzie.press_jump()
	var peak: float = 0.0
	var ticks: int = 0
	await steps(1)
	while (main.ozzie.airborne or ticks < 3) and ticks < 90:
		await steps(1)
		ticks += 1
		peak = maxf(peak, main.ozzie.global_position.y)
	check_near(peak, 1.0, 0.08, "feet rise about a meter")
	check_near(ticks / 60.0, 0.5, 0.05, "airtime")


func test_jump_buffer_and_coyote_time() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	main.ozzie.press_jump()
	await seconds(0.42)
	check(main.ozzie.airborne, "still in the air")
	main.ozzie.press_jump()
	await seconds(0.25)
	check(main.ozzie.airborne and main.ozzie.global_position.y > 0.3, "buffered jump fired")

	# Run off the ottoman and press a little late.
	place(main, Vector3(0.2, 0.46, 2.85), Vector3.RIGHT)
	await steps(4)
	main.ozzie.move_input = Vector3.RIGHT
	for tick: int in 60:
		await steps(1)
		if main.ozzie.airborne:
			break
	await steps(4)
	main.ozzie.press_jump()
	await steps(2)
	check(main.ozzie.velocity.y > 5.0, "coyote jump fired")


func test_auto_duck_glides_under_the_coffee_table_both_ways() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.95), Vector3.BACK)
	for line: Array in [
		[Vector3(-2.0, 0, -1.95), Vector3.BACK], [Vector3(-2.0, 0, 1.9), Vector3.FORWARD],
		[Vector3(-0.3, 0, -0.1), Vector3.LEFT], [Vector3(-3.7, 0, -0.1), Vector3.RIGHT],
		# Off center, where a leg is in the way of a careless run.
		[Vector3(-1.32, 0, -1.95), Vector3.BACK], [Vector3(-2.68, 0, 1.9), Vector3.FORWARD],
	]:
		place(main, line[0], line[1])
		await steps(2)
		var run: Dictionary = await _run(main, line[1], 1.0)
		var travelled: float = (run["end"] as Vector3).distance_to(line[0])
		check(run["low"], "ducked from %s" % line[0])
		check(travelled > 3.4, "came out the far side from %s, %.2f m" % [line[0], travelled])
		check(run["slowest"] > 3.6, "no snag from %s, slowest %.2f" % [line[0], run["slowest"]])
		check(not main.ozzie.is_low, "stood up again after %s" % line[0])
	check_eq(main.ozzie.recoveries, 0, "never had to be rescued")


func test_dining_dash_through_both_chairs() -> void:
	var main: Main = await boot_sandbox(Vector3(3.6, 0, -3.1), Vector3.BACK)
	for offset: float in [0.0, 0.10, -0.10, 0.2, -0.2]:
		for side: float in [1.0, -1.0]:
			var start: Vector3 = Vector3(3.6 + offset, 0, -3.1 * side)
			place(main, start, Vector3(0, 0, side))
			await steps(2)
			var run: Dictionary = await _run(main, Vector3(0, 0, side), 1.55)
			var end: Vector3 = run["end"]
			check(run["low"], "low through the chairs at %+.2f" % offset)
			check(end.z * side > 2.3, "cleared all three at %+.2f, reached %.2f" % [offset, end.z])
			check(run["slowest"] > 3.0, "slowest %.2f at %+.2f" % [run["slowest"], offset])


func test_zoomies_speed_still_fits_through_tunnels() -> void:
	var main: Main = await boot_sandbox(Vector3(3.6, 0, -3.1), Vector3.BACK)
	main.ozzie.zoomies = true
	var run: Dictionary = await _run(main, Vector3.BACK, 1.35)
	check((run["end"] as Vector3).z > 2.3, "burst dining dash")
	place(main, Vector3(-2, 0, -1.95), Vector3.BACK)
	main.ozzie.zoomies = true
	run = await _run(main, Vector3.BACK, 0.85)
	check((run["end"] as Vector3).z > 1.3, "burst coffee table")


func test_releasing_duck_and_jumping_inside_a_tunnel_are_safe() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -0.1), Vector3.BACK)
	main.ozzie.duck_held = true
	main.ozzie.global_position = Vector3(-2, 0, -0.1)
	await steps(6)
	main.ozzie.duck_held = false
	await seconds(0.5)
	check(main.ozzie.is_low, "stays low below the top")
	main.ozzie.press_jump()
	await seconds(0.3)
	check_near(main.ozzie.global_position.y, 0.0, 0.03, "no jump into the underside")
	main.ozzie.press_pounce()
	await steps(5)
	check(main.ozzie.is_low, "a pounce keeps the duck under cover")
	await _run(main, Vector3.BACK, 0.6)
	check(not main.ozzie.is_low, "stands once clear")


func test_bad_spots_heal_themselves() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	for spot: Vector3 in [Vector3(-2, 0, -0.1), Vector3(3.6, 0, 1.6), Vector3(0.55, 0.1, -2.65)]:
		place(main, OPEN_FLOOR, Vector3.FORWARD)
		await steps(20)
		main.ozzie.global_position = spot
		await seconds(0.8)
		var body: Ozzie = main.ozzie
		check(body.global_position.y > -0.03, "above the floor from %s" % spot)
		check(body.is_low or body.can_stand(), "fits where he is from %s" % spot)
		var before: Vector3 = body.global_position
		await _run(main, Vector3.BACK if spot.z < 1.0 else Vector3.FORWARD, 0.6)
		check(body.global_position.distance_to(before) > 1.0, "free to run from %s" % spot)


func test_does_not_duck_beside_solid_furniture() -> void:
	var main: Main = await boot_sandbox(Vector3(0.95, 0, -1.4))
	for line: Array in [
		[Vector3(0.95, 0, -1.4), Vector3.FORWARD], [Vector3(-5.2, 0, -1.8), Vector3.FORWARD],
		[Vector3(0.55, 0, -1.4), Vector3.FORWARD], [Vector3(1.6, 0, 2.2), Vector3.LEFT],
	]:
		place(main, line[0], line[1])
		await steps(2)
		var run: Dictionary = await _run(main, line[1], 0.6)
		check(not run["low"], "upright beside solids from %s" % line[0])


func test_manual_duck_slides_then_scampers() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 3.8))
	main.ozzie.move_input = Vector3.FORWARD
	await seconds(0.3)
	main.ozzie.duck_held = true
	await steps(2)
	check(main.ozzie.is_low, "low at once")
	check(main.ozzie.slide_timer > 0.0, "starts with a slide")
	await seconds(0.4)
	check_near(main.ozzie.horizontal_speed(), Ozzie.LOW_SPEED, 0.1, "scamper speed")
	main.ozzie.duck_held = false
	await seconds(0.35)
	check(not main.ozzie.is_low, "stands on release in the open")


## Runs, jumps at `jump_at` meters along the way and reports where it ended.
func _vault(main: Main, start: Vector3, direction: Vector3, jump_at: float, time: float) -> Dictionary:
	place(main, start, direction)
	await steps(2)
	main.ozzie.move_input = direction
	var peak: float = 0.0
	var tops: Array[StringName] = []
	var jumped: bool = false
	for tick: int in roundi(time * 60.0):
		await steps(1)
		var along: float = (main.ozzie.global_position - start).dot(direction)
		if not jumped and along >= jump_at:
			jumped = true
			main.ozzie.press_jump()
		peak = maxf(peak, main.ozzie.global_position.y)
		if not main.ozzie.airborne and not tops.has(main.ozzie.support_id):
			tops.append(main.ozzie.support_id)
	return {"end": main.ozzie.global_position, "peak": peak, "tops": tops}


func test_vaults_over_every_marked_top() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	# Start, direction, distance to the lip, furniture.
	for line: Array in [
		[Vector3(-2.0, 0, -0.95), Vector3.FORWARD, 1.35, &"couch"],
		[Vector3(-0.1, 0, -0.1), Vector3.LEFT, 0.7, &"coffee_table"],
		[Vector3(1.0, 0, 0.0), Vector3.RIGHT, 1.35, &"dining_table"],
		[Vector3(2.2, 0, 2.85), Vector3.LEFT, 1.25, &"ottoman"],
	]:
		var lip: float = line[2]
		# Early, ideal and late presses all work.
		for before: float in [1.0, 0.6, 0.35]:
			if lip - before < 0.0:
				continue
			var run: Dictionary = await _vault(main, line[0], line[1], lip - before, 0.75)
			var travelled: float = ((run["end"] as Vector3) - (line[0] as Vector3)).dot(line[1])
			check(travelled > lip + 0.2, "%s from %.2f m: got onto or over it, %.2f m" % [
				line[3], before, travelled,
			])


func test_couch_back_vault_from_the_rear_lane() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	for x: float in [-2.0, -2.9, -1.2]:
		var run: Dictionary = await _vault(main, Vector3(x, 0, -4.6), Vector3.BACK, 0.15, 1.2)
		check((run["end"] as Vector3).z > -2.3, "over the backrest at x %.1f, z %.2f" % [
			x, (run["end"] as Vector3).z,
		])


func test_blanket_gives_one_springy_rebound() -> void:
	var main: Main = await boot_sandbox(Vector3(-1.9, 0, 2.6), Vector3.LEFT)
	var bounces: Array[int] = [0]
	main.ozzie.bounced.connect(func() -> void: bounces[0] += 1)
	main.ozzie.global_position = Vector3(-4.0, 0.9, 2.6)
	main.ozzie.airborne = true
	var top: float = 0.0
	for tick: int in 70:
		await steps(1)
		if bounces[0] > 0:
			top = maxf(top, main.ozzie.global_position.y)
	check_eq(bounces[0], 1, "exactly one rebound")
	check_near(top, 0.28 + 0.65, 0.09, "rebound height")
	var run: Dictionary = await _run(main, Vector3.RIGHT, 0.6)
	check((run["end"] as Vector3).x > -3.0, "walked off the pile")
	main.ozzie.move_input = Vector3.LEFT
	await seconds(1.0)
	check_eq(bounces[0], 2, "rearmed after leaving")


func test_pounce_distance_cooldown_and_aim() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	var ozzie: Ozzie = main.ozzie
	ozzie.pounce_target = Vector3(1.6, 0, -0.4)
	var start: Vector3 = ozzie.global_position
	ozzie.press_pounce()
	check(ozzie.pounce_timer > 0.0, "accepted")
	await steps(12)
	check_near(ozzie.global_position.distance_to(start), 1.35, 0.08, "burst length")
	check(ozzie.global_position.z < start.z, "heads for the dot without input")
	await seconds(0.3)
	ozzie.press_pounce()
	check(ozzie.pounce_timer <= 0.0, "still cooling down")
	await seconds(0.3)
	ozzie.press_pounce()
	check(ozzie.pounce_timer > 0.0, "ready after 0.75 s")

	place(main, OPEN_FLOOR, Vector3.FORWARD)
	ozzie.pounce_target = OPEN_FLOOR + Vector3(1.0, 0, 0.0)
	ozzie.pounce_target_teasing = true
	ozzie.move_input = Vector3.FORWARD
	ozzie.press_pounce()
	check_near(
		rad_to_deg(ozzie.facing.angle_to(Vector3.FORWARD)), 25.0, 0.5, "aim help is capped at 25 degrees"
	)


func test_sharp_turns_skid_and_gentle_ones_do_not() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 3.9))
	var skids: Array[float] = []
	main.ozzie.skidded.connect(func(turn: float) -> void: skids.append(turn))
	main.ozzie.move_input = Vector3.FORWARD
	await seconds(0.4)
	main.ozzie.move_input = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(45))
	await seconds(0.55)
	check_eq(skids.size(), 0, "45 degrees is a clean turn")
	main.ozzie.move_input = main.ozzie.move_input.rotated(Vector3.UP, deg_to_rad(-90))
	await steps(3)
	check_eq(skids.size(), 1, "90 degrees skids")
	check(main.ozzie.skid_timer > 0.0, "drift time")


func test_walls_and_solids_hold_at_pounce_speed() -> void:
	var main: Main = await boot_sandbox(OPEN_FLOOR)
	for line: Array in [
		[Vector3(5.4, 0, 3.5), Vector3.RIGHT], [Vector3(-5.4, 0, 1.0), Vector3.LEFT],
		[Vector3(2.8, 0, -4.4), Vector3.FORWARD], [Vector3(2.8, 0, 4.4), Vector3.BACK],
	]:
		place(main, line[0], line[1])
		main.ozzie.move_input = line[1]
		main.ozzie.press_pounce()
		await seconds(0.5)
		check(
			absf(main.ozzie.global_position.x) < 5.85 and absf(main.ozzie.global_position.z) < 4.85,
			"stayed inside at %s" % main.ozzie.global_position
		)
	check_eq(main.ozzie.recoveries, 0, "no rescue needed")
