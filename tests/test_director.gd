extends "res://tests/base_test.gd"
## The laser as playmate: routing, lead, teasing and coming back.

const ChaseDirector: GDScript = preload("res://scripts/chase_director.gd")
const ChaseRoutes: GDScript = preload("res://scripts/chase_routes.gd")
const Bot: GDScript = preload("res://tests/bot_player.gd")


func _start(main: Main) -> void:
	main.start_run()
	while main.state != Main.State.PLAYING:
		await steps(1)


func _add_bot(main: Main) -> Bot:
	var bot: Bot = Bot.new()
	add_child(bot)
	bot.setup(main)
	return bot


func test_every_route_is_reachable_and_clear() -> void:
	var main: Main = boot_game()
	await steps(3)
	var families: Dictionary[int, int] = {}
	var ids: Dictionary[StringName, bool] = {}
	for crossing: ChaseRoutes.Crossing in main.director.crossings:
		check(not ids.has(crossing.id), "%s is unique" % crossing.id)
		ids[crossing.id] = true
		families[crossing.family] = families.get(crossing.family, 0) + 1
		for end: Vector2 in [crossing.entrance(), crossing.exit()]:
			check(main.director.nav.is_open(end, 0.24), "%s starts and ends in the clear" % crossing.id)
			var path: PackedVector2Array = main.director.nav.find_path(Vector2(1.6, 1.6), end)
			check(path.size() >= 2, "%s is reachable" % crossing.id)
		if crossing.family == RoomLayout.Family.AROUND:
			for index: int in crossing.points.size() - 1:
				check(
					main.director.nav.line_is_open(
						crossing.points[index], crossing.points[index + 1], 0.2
					),
					"%s has room for his body at %d" % [crossing.id, index]
				)
	for family: int in [1, 2, 3]:
		check(families.get(family, 0) >= 4, "family %d has choices" % family)


func test_opening_is_the_sunbeam_route() -> void:
	var main: Main = boot_game()
	await steps(2)
	check(main.laser.tip.distance_to(RoomLayout.OPENING_DOT) < 0.05, "dot waits on the landing")
	var chosen: Array[StringName] = []
	main.director.crossing_chosen.connect(
		func(crossing: ChaseRoutes.Crossing) -> void: chosen.append(crossing.id)
	)
	await _start(main)
	check_eq(chosen, [&"coffee_under", &"tote_loop"] as Array[StringName], "opening pair")


func test_routing_alternates_families_and_avoids_repeats() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _start(main)
	_add_bot(main)
	var heights: Dictionary[String, bool] = {}
	var stray: String = ""
	var jump: float = 0.0
	var last: Vector3 = main.director.walker.position
	while main.director.history.size() < 14 and main.time_left > 1.0:
		await steps(1)
		var tip: Vector3 = main.director.walker.position
		jump = maxf(jump, tip.distance_to(last))
		last = tip
		if absf(tip.x) > 6.0 or absf(tip.z) > 5.0 or tip.y < -0.01 or tip.y > 1.1:
			stray = str(tip)
		heights["floor" if tip.y < 0.02 else "raised"] = true
	var history: Array[StringName] = main.director.history
	check(history.size() >= 14, "14 set pieces inside a run, got %d" % history.size())
	check_eq(stray, "", "the dot stays in the room")
	check(jump < 0.75, "the dot never teleports, biggest step %.2f m" % jump)
	check_eq(heights.size(), 2, "floors and tops both get lit")
	var changes: int = 0
	var seen: Dictionary[int, int] = {}
	for index: int in history.size():
		var crossing: ChaseRoutes.Crossing = ChaseRoutes.find(main.director.crossings, history[index])
		seen[crossing.family] = seen.get(crossing.family, 0) + 1
		if index == 0:
			continue
		var before: ChaseRoutes.Crossing = ChaseRoutes.find(
			main.director.crossings, history[index - 1]
		)
		changes += int(before.family != crossing.family)
		check(before.obstacles[0] != crossing.obstacles[0], "no immediate repeat of %s" % crossing.id)
	check_eq(seen.size(), 3, "Over, Under and Around all appear")
	check(changes >= roundi(history.size() * 0.6), "families rotate, %d changes" % changes)


func test_different_seeds_give_different_chases() -> void:
	var lines: Array[String] = []
	for seed_value: int in [1, 2, 3]:
		var main: Main = boot_game()
		await steps(2)
		seed_chase(main, seed_value)
		await _start(main)
		var bot: Bot = _add_bot(main)
		while main.director.history.size() < 8 and main.time_left > 30.0:
			await steps(1)
		var line: String = ",".join(main.director.history)
		if not lines.has(line):
			lines.append(line)
		bot.free()
		main.free()
	check(lines.size() >= 2, "replays vary: %s" % str(lines))


func test_leads_at_a_playful_distance() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _start(main)
	_add_bot(main)
	await seconds(1.5)
	var close: int = 0
	var fastest: float = 0.0
	for tick: int in 20 * 60:
		await steps(1)
		close += int(main.director.gap <= 3.0)
		if not main.director.is_teasing():
			fastest = maxf(fastest, main.director.speed)
	check(close > 20 * 60 * 0.75, "in the hot band %d%% of the time" % (close / 12))
	check(fastest <= ChaseDirector.DART_SPEED + 0.01, "speed stays capped, %.2f" % fastest)


func test_idle_dog_is_coaxed_from_nearby_floor() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _start(main)
	await seconds(8.0)
	var teases: Array[int] = [0]
	main.director.tease_started.connect(func(_at: Vector3) -> void: teases[0] += 1)
	var near: int = 0
	var longest_absence: int = 0
	var absent: int = 0
	for tick: int in 20 * 60:
		await steps(1)
		absent = absent + 1 if main.director.gap > 3.5 else 0
		longest_absence = maxi(longest_absence, absent)
		near += int(main.director.gap < 2.6)
	check(near > 10 * 60, "mostly close by, %d%%" % (near / 12))
	check(longest_absence < 4 * 60, "never gone for long, %.1f s" % (longest_absence / 60.0))
	check(teases[0] >= 2, "keeps inviting a pounce, %d" % teases[0])


func test_wandering_off_brings_the_dot_back() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _start(main)
	var bot: Bot = _add_bot(main)
	await seconds(4.0)
	bot.enabled = false
	place(main, Vector3(5.3, 0, 4.2), Vector3.FORWARD)
	var closest: float = INF
	for tick: int in 9 * 60:
		main.ozzie.move_input = Vector3.FORWARD if (tick / 50) % 2 == 0 else Vector3.BACK
		await steps(1)
		closest = minf(closest, main.director.gap)
	check(closest < 2.8, "the dot found him again, closest %.2f m" % closest)


func test_pounce_during_a_tease_scores_almost_once() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _start(main)
	# Wait where he is until the dot comes back and wiggles.
	for tick: int in 30 * 60:
		await steps(1)
		if main.director.is_teasing():
			break
	check(main.director.is_teasing(), "teasing")
	var tip: Vector3 = main.director.walker.position
	var clear: Vector3 = Vector3(tip.x, 0.0, tip.z)
	var away: Vector3 = Vector3(main.ozzie.global_position.x - tip.x, 0, main.ozzie.global_position.z - tip.z)
	place(main, clear + away.normalized() * 1.1, -away)
	await steps(1)
	main.press_pounce()
	await seconds(0.3)
	check_eq(main.flow.almosts, 1, "one almost")
	check(not main.director.is_teasing(), "the dot slipped away")
	check_eq(main.hud.current_callout(), "ALMOST!", "callout")
	await seconds(0.2)
	check(main.laser.tip.distance_to(tip) > 0.5, "and kept going")


func test_final_tease_comes_even_on_a_low_score() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _start(main)
	_add_bot(main).use_pounce = false
	main.time_left = 10.0
	var last: Array[float] = [INF]
	main.director.tease_started.connect(func(_at: Vector3) -> void: last[0] = main.time_left)
	while main.state == Main.State.PLAYING:
		await steps(1)
	check(last[0] < 3.1, "a goodbye tease, seen with %.1f s left" % last[0])


func test_beam_reaches_floor_and_ducks_under_cover() -> void:
	var main: Main = boot_game()
	await steps(4)
	check(main.laser.beam_clear, "open floor sees the whole beam")
	main.director.walker.position = Vector3(-2.2, 0, 0.2)
	await steps(2)
	check(not main.laser.beam_clear, "the table top clips it")
	check(main.laser.tip.y < 0.03, "the dot is on the floor below")
