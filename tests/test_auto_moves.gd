extends "res://tests/base_test.gd"
## Over and Under with steering alone. Nothing in this file presses jump or
## duck, except the two tests about the optional manual buttons.

const ChaseDirector: GDScript = preload("res://scripts/chase_director.gd")
const ChaseRoutes: GDScript = preload("res://scripts/chase_routes.gd")
const SurfaceWalker: GDScript = preload("res://scripts/surface_walker.gd")

const TICK: float = 1.0 / 60.0


## Holds one direction from `start` and reports what happened:
## jumps, landings, low, tricks, end, fastest speed and the longest time in
## ticks that he stood still while pushing.
func _push(
	main: Main, start: Vector3, direction: Vector3, time: float,
	over: Array[StringName] = [], strength: float = 1.0
) -> Dictionary:
	var tricks: Array[String] = []
	var counts: Dictionary[String, int] = {"jumps": 0, "landings": 0, "still": 0}
	var on_trick: Callable = func(family: int, label: String, id: StringName) -> void:
		tricks.append("%s %s@%s" % [RoomLayout.Family.keys()[family], label, id])
	var on_jump: Callable = func() -> void: counts["jumps"] += 1
	var on_land: Callable = func(_s: StringName, _i: float, _f: StringName) -> void:
		counts["landings"] += 1
	place(main, start, direction)
	main.tricks.reset()
	await steps(2)
	main.tricks.trick.connect(on_trick)
	main.ozzie.jumped.connect(on_jump)
	main.ozzie.landed.connect(on_land)
	main.ozzie.over_targets = over
	main.ozzie.move_input = direction.normalized() * strength
	var low: bool = false
	var still: int = 0
	var fastest: float = 0.0
	for tick: int in roundi(time * 60.0):
		await steps(1)
		main.tricks.tick(TICK)
		low = low or main.ozzie.is_low
		fastest = maxf(fastest, main.ozzie.horizontal_speed())
		still = still + 1 if tick > 12 and main.ozzie.horizontal_speed() < 0.5 else 0
		counts["still"] = maxi(counts["still"], still)
	main.ozzie.move_input = Vector3.ZERO
	main.tricks.trick.disconnect(on_trick)
	main.ozzie.jumped.disconnect(on_jump)
	main.ozzie.landed.disconnect(on_land)
	return {
		"jumps": counts["jumps"], "landings": counts["landings"], "still": counts["still"],
		"low": low, "fastest": fastest, "tricks": tricks, "end": main.ozzie.global_position,
	}


func test_steering_into_solid_furniture_vaults_it_from_every_side() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	# Start, direction, time, distance that proves he is on or past it, trick.
	for line: Array in [
		[Vector3(-2.0, 0, -1.4), Vector3.FORWARD, 0.9, 1.4, "OVER Couch Leap!@couch"],
		[Vector3(-2.0, 0, -4.6), Vector3.BACK, 0.9, 1.5, "OVER Couch Leap!@couch"],
		[Vector3(0.12, 0, -3.0), Vector3.LEFT, 0.9, 1.0, "OVER Couch Leap!@couch"],
		[Vector3(-3.9, 0, -3.0), Vector3.RIGHT, 0.9, 1.0, "OVER Couch Leap!@couch"],
		[Vector3(1.8, 0, 2.85), Vector3.LEFT, 0.9, 2.3, "OVER Stool Vault!@ottoman"],
		[Vector3(-1.4, 0, 2.85), Vector3.RIGHT, 0.9, 2.3, "OVER Stool Vault!@ottoman"],
		[Vector3(0.2, 0, 1.5), Vector3.BACK, 0.8, 2.0, "OVER Stool Vault!@ottoman"],
		[Vector3(0.2, 0, 4.5), Vector3.FORWARD, 0.8, 2.3, "OVER Stool Vault!@ottoman"],
		[Vector3(-4.62, 0, -1.6), Vector3.FORWARD, 0.8, 2.0, "OVER Table Hop!@side_table"],
	]:
		var run: Dictionary = await _push(main, line[0], line[1], line[2])
		var travelled: float = ((run["end"] as Vector3) - (line[0] as Vector3)).dot(line[1])
		var from: String = "%s going %s" % [line[4], line[1]]
		check(run["jumps"] >= 1, "leaps by himself: %s" % from)
		check(run["landings"] >= 1, "and lands, for dust and sound: %s" % from)
		check(travelled > line[3], "gets over %s, %.2f m" % [from, travelled])
		check((run["tricks"] as Array).has(line[4]), "pays %s, got %s" % [from, run["tricks"]])
	check_eq(main.ozzie.recoveries, 0, "no rescues")


func test_a_standing_start_against_the_couch_still_clears_it() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	for line: Array in [
		[Vector3(-2.0, 0, -2.29), Vector3.FORWARD], [Vector3(-2.0, 0, -3.91), Vector3.BACK],
	]:
		var run: Dictionary = await _push(main, line[0], line[1], 0.8)
		var travelled: float = ((run["end"] as Vector3) - (line[0] as Vector3)).dot(line[1])
		check(run["jumps"] >= 1 and travelled > 0.6, "up from nose to cushion, %.2f m" % travelled)


func test_the_blanket_bounces_him_along_without_a_jump() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	for offset: float in [-0.2, 0.0, 0.2]:
		var run: Dictionary = await _push(
			main, Vector3(-2.4, 0, 2.6 + offset), Vector3.LEFT, 0.9
		)
		check_eq(
			run["tricks"], ["OVER Blanket Bounce!@blanket"] as Array[String], "bounce at %+.1f" % offset
		)


func test_every_low_opening_is_ducked_from_every_open_side() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	var table: String = "UNDER Under the Table!@coffee_table"
	var dining: String = "UNDER Under the Table!@dining_table"
	for line: Array in [
		[Vector3(-2.0, 0, -1.5), Vector3.BACK, 0.75, table],
		[Vector3(-2.0, 0, 1.4), Vector3.FORWARD, 0.65, table],
		[Vector3(-0.2, 0, -0.1), Vector3.LEFT, 0.85, table],
		[Vector3(-3.8, 0, -0.1), Vector3.RIGHT, 0.85, table],
		[Vector3(1.8, 0, 0.0), Vector3.RIGHT, 0.80, dining],
		[Vector3(5.4, 0, 0.0), Vector3.LEFT, 0.85, dining],
		[Vector3(3.6, 0, 2.9), Vector3.FORWARD, 0.55, "UNDER Chair Dash!@chair_south"],
		[Vector3(3.6, 0, -2.9), Vector3.BACK, 0.55, "UNDER Chair Dash!@chair_north"],
		[Vector3(2.4, 0, 1.65), Vector3.RIGHT, 0.55, "UNDER Chair Dash!@chair_south"],
		[Vector3(4.8, 0, -1.65), Vector3.LEFT, 0.55, "UNDER Chair Dash!@chair_north"],
	]:
		var run: Dictionary = await _push(main, line[0], line[1], line[2])
		var from: String = "%s going %s" % [line[3], line[1]]
		check(run["low"], "folds by himself: %s" % from)
		check_eq(run["jumps"], 0, "no leap for an open tunnel: %s" % from)
		check((run["tricks"] as Array).has(line[3]), "pays %s, got %s" % [from, run["tricks"]])
		check(run["still"] < 6, "no snag: %s" % from)


func test_slanted_approaches_still_go_under() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	for degrees: float in [-45.0, -33.0, -12.0, 12.0, 33.0, 45.0]:
		var direction: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(degrees))
		var run: Dictionary = await _push(
			main, Vector3(-2.0, 0, -0.65) - direction * 0.9, direction, 0.7
		)
		check(run["low"] and run["jumps"] == 0, "ducks at %+.0f degrees" % degrees)
		check(run["still"] < 6, "keeps moving at %+.0f degrees" % degrees)


func test_the_laser_on_a_table_top_turns_under_into_over() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	for line: Array in [
		[&"coffee_table", Vector3(-2.0, 0, -1.6), Vector3.BACK, 0.75],
		[&"coffee_table", Vector3(-0.2, 0, -0.1), Vector3.LEFT, 0.85],
		[&"dining_table", Vector3(1.6, 0, 0.0), Vector3.RIGHT, 0.75],
	]:
		var id: StringName = line[0]
		var trick: String = "OVER Table Hop!@%s" % id
		var over: Dictionary = await _push(main, line[1], line[2], line[3], [id])
		check(over["jumps"] >= 1 and (over["tricks"] as Array).has(trick), "over the %s: %s" % [id, over])
		check(not over["low"], "does not fold first at the %s" % id)
		var under: Dictionary = await _push(main, line[1], line[2], line[3])
		check(under["low"] and under["jumps"] == 0, "under the %s otherwise: %s" % [id, under])


## The same choice, decided by the real laser in a real run.
func test_the_director_tells_him_which_tops_to_take() -> void:
	var main: Main = boot_game()
	await steps(2)
	main.press_jump()
	while main.state != Main.State.PLAYING:
		await steps(1)
	var director: ChaseDirector = main.director
	place(main, Vector3(-2.0, 0, -1.6), Vector3.BACK)
	director.state = ChaseDirector.State.IDLE
	director.walker.reset(main.get_world_3d().direct_space_state, Vector3(-2.0, 0.54, -0.1))
	await steps(1)
	check_eq(main.ozzie.over_targets, [&"coffee_table"] as Array[StringName], "dot on top")
	main.ozzie.move_input = Vector3.BACK
	var leapt: Array[bool] = [false]
	main.ozzie.jumped.connect(func() -> void: leapt[0] = true)
	await seconds(0.8)
	main.ozzie.move_input = Vector3.ZERO
	check(leapt[0], "he leaps for it")
	check_eq(main.flow.tricks.get("Table Hop!", 0), 1, "and it scores")

	for dot: Vector3 in [Vector3(-2.0, 0, -0.1), Vector3(-2.0, 0, 1.2)]:
		director.walker.reset(main.get_world_3d().direct_space_state, dot)
		await steps(1)
		check_eq(main.ozzie.over_targets.size(), 0, "dot on the floor at %s" % dot)

	# The dot crossed the top and waits beyond. He is still on the near side.
	place(main, Vector3(-2.0, 0, -1.6), Vector3.BACK)
	director.walker.reset(main.get_world_3d().direct_space_state, Vector3(-2.0, 0, -1.3))
	director.walker.start_leg(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.LINK, ChaseRoutes.Mode.SURFACE, [Vector3(-2.0, 0, 1.2)]
	))
	director.walker.advance(20.0)
	await steps(1)
	check(director.walker.position.y < 0.02, "the dot is down again")
	check(main.ozzie.over_targets.has(&"coffee_table"), "the route still leads over")
	main.ozzie.global_position = Vector3(-2.0, 0, 1.0)
	await steps(1)
	check_eq(main.ozzie.over_targets.size(), 0, "done once he is past it too")


func test_a_table_leg_in_the_way_is_hopped() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	var run: Dictionary = await _push(main, Vector3(0.0, 0, 0.39), Vector3.LEFT, 0.9)
	check(run["jumps"] >= 1, "no way in there, so over: %s" % run)
	check((run["end"] as Vector3).x < -2.0, "and onward")


func test_walls_and_untagged_solids_never_trigger_a_leap() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	for line: Array in [
		[Vector3(5.2, 0, 3.8), Vector3.RIGHT], [Vector3(-5.2, 0, 0.8), Vector3.LEFT],
		[Vector3(2.8, 0, -4.2), Vector3.FORWARD], [Vector3(2.8, 0, 4.2), Vector3.BACK],
		[Vector3(5.2, 0, 4.2), Vector3(1, 0, 1)], [Vector3(-5.2, 0, -4.2), Vector3(-1, 0, -1)],
		# The tote is an Around prop, so he scoots past it. Ends short of the couch.
		[Vector3(0.55, 0, -1.4), Vector3.FORWARD], [Vector3(1.8, 0, -2.65), Vector3.LEFT, 0.5],
	]:
		var run: Dictionary = await _push(main, line[0], line[1], line[2] if line.size() > 2 else 1.0)
		check_eq(run["jumps"], 0, "stays down at %s going %s" % [line[0], line[1]])


func test_leaps_need_a_deliberate_push() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	var nose_to_couch: Vector3 = Vector3(-2.0, 0, -2.29)
	var run: Dictionary = await _push(main, nose_to_couch, Vector3.FORWARD, 1.0, [], 0.0)
	check_eq(run["jumps"], 0, "standing still")
	run = await _push(main, nose_to_couch, Vector3.FORWARD, 1.0, [], 0.35)
	check_eq(run["jumps"], 0, "leaning on it with a light stick")
	run = await _push(main, Vector3(-3.4, 0, -2.29), Vector3.RIGHT, 0.7)
	check_eq(run["jumps"], 0, "running along the front")
	run = await _push(
		main, Vector3(-3.4, 0, -2.29), Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(20.0)), 0.7
	)
	check_eq(run["jumps"], 0, "brushing it at a shallow angle")
	run = await _push(main, Vector3(0.95, 0, 1.2), Vector3.BACK, 0.8)
	check_eq(run["jumps"], 0, "clipping past the side of the ottoman")


func test_a_blocked_leap_is_not_repeated_like_a_pogo_stick() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	# An invisible pane above the front edge of the couch stops every leap.
	var pane: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(8.0, 3.0, 0.04)
	shape.shape = box
	pane.add_child(shape)
	pane.position = Vector3(-2.0, 1.5, -2.45)
	main.add_child(pane)
	await steps(2)
	var run: Dictionary = await _push(main, Vector3(-2.0, 0, -1.4), Vector3.FORWARD, 4.0)
	check(run["jumps"] <= 2, "gives up after %d leaps in 4 s" % run["jumps"])
	pane.free()
	await steps(1)
	run = await _push(main, Vector3(-2.0, 0, -1.4), Vector3.FORWARD, 0.8)
	check(run["jumps"] >= 1, "tries again on the next approach")


## Every piece from many sides and angles, legs and corners included.
func test_pushing_anywhere_never_jams_him() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	var tried: int = 0
	for item: RoomLayout.Furniture in main.room.furniture:
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var across: Vector3 = side.cross(Vector3.UP).abs()
			var edge: Vector3 = item.position + side * (item.size * 0.5).dot(side.abs())
			for line: Vector2 in [Vector2(-0.85, 0.0), Vector2(0.85, 45.0), Vector2(0.4, -57.0)]:
				var aim: Vector3 = edge + across * (item.size * 0.5).dot(across) * line.x
				var direction: Vector3 = (-side).rotated(Vector3.UP, deg_to_rad(line.y))
				var start: Vector3 = aim - direction * 0.8
				if not main.director.nav.is_open(Vector2(start.x, start.z), 0.22):
					continue
				tried += 1
				var run: Dictionary = await _push(main, start, direction, 0.7)
				var end: Vector3 = run["end"]
				var at_wall: bool = absf(end.x) > 5.7 or absf(end.z) > 4.7
				check(
					run["still"] < 12 or at_wall,
					"jammed for %d ticks by %s going %s from %s" % [run["still"], item.id, direction, start]
				)
				check(
					run["fastest"] < 5.2,
					"flung at %.1f m/s by %s going %s" % [run["fastest"], item.id, direction]
				)
	check(tried > 60, "tried %d approaches" % tried)
	check_eq(main.ozzie.recoveries, 0, "no rescues")


func test_turning_away_from_a_face_is_a_clean_start() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.4), Vector3.FORWARD)
	main.ozzie.duck_held = true
	main.ozzie.move_input = Vector3.FORWARD
	await seconds(0.7)
	main.ozzie.move_input = Vector3.BACK
	var sideways: float = 0.0
	for tick: int in 45:
		await steps(1)
		sideways = maxf(sideways, absf(main.ozzie.velocity.x))
	main.ozzie.duck_held = false
	check(sideways < 0.3, "leaves the couch in a straight line, %.2f m/s aside" % sideways)


# --- Optional buttons ----------------------------------------------------


func test_jump_button_still_takes_the_table_top() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.6), Vector3.BACK)
	main.ozzie.move_input = Vector3.BACK
	await seconds(0.08)
	main.ozzie.press_jump()
	await steps(2)
	check(main.ozzie.airborne, "Space beats the automatic duck")
	var top: float = 0.0
	for tick: int in 20:
		await steps(1)
		top = maxf(top, main.ozzie.global_position.y)
	check(top > 0.6, "high enough for the table, %.2f m" % top)


func test_duck_button_keeps_him_down() -> void:
	var main: Main = await boot_sandbox(Vector3(-2, 0, -1.4), Vector3.FORWARD)
	var jumps: Array[int] = [0]
	main.ozzie.jumped.connect(func() -> void: jumps[0] += 1)
	main.ozzie.duck_held = true
	main.ozzie.over_targets = [&"coffee_table"]
	main.ozzie.move_input = Vector3.FORWARD
	await seconds(1.0)
	check_eq(jumps[0], 0, "no leap at the couch while duck is held")
	main.ozzie.move_input = Vector3.BACK
	await seconds(1.0)
	check_eq(jumps[0], 0, "and under the table, even with the dot on top")
	check(main.ozzie.global_position.z > 0.6, "out the far side")
	main.ozzie.duck_held = false
