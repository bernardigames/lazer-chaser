extends "res://tests/base_test.gd"
## Boot, run states, retry, input and saving, through the real main scene.

const Bot: GDScript = preload("res://tests/bot_player.gd")
const SaveData: GDScript = preload("res://scripts/save_data.gd")
const Hud: GDScript = preload("res://scripts/hud.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")


func _play(main: Main) -> void:
	main.press_jump()
	while main.state != Main.State.PLAYING:
		await steps(1)


func _finish(main: Main) -> void:
	main.time_left = 0.05
	for tick: int in 6 * 60:
		await steps(1)
		if main.state == Main.State.RECAP:
			return


func _key(physical: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = physical
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_project_boots_the_3d_scene() -> void:
	check_eq(
		ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/main.tscn", "main"
	)
	var main: Main = boot_game()
	await steps(10)
	check_eq(main.state, Main.State.READY, "waits on the title")
	check(main.find_children("*", "DirectionalLight3D", true, false).size() > 0, "sun")
	check(main.find_children("*", "WorldEnvironment", true, false).size() == 1, "environment")
	check(main.camera.current, "3D camera")
	var held: Vector3 = main.ozzie.global_position
	main.ozzie.move_input = Vector3.RIGHT
	main.press_pounce()
	await seconds(0.3)
	check(main.ozzie.global_position.distance_to(held) < 0.02, "Ozzie waits for the start")


func test_opening_leap_lands_by_the_dot() -> void:
	var main: Main = boot_game()
	await steps(2)
	main.press_jump()
	check_eq(main.state, Main.State.OPENING, "wind-up")
	check_near(main.time_left, 60.0, 0.0, "clock waits for takeoff")
	while main.state != Main.State.PLAYING:
		await steps(1)
	check(main.ozzie.velocity.y > 4.0, "took off")
	main.ozzie.move_input = Vector3.BACK
	var start: float = main.ozzie.global_position.z
	for tick: int in 60:
		await steps(1)
		if not main.ozzie.airborne:
			break
	check_near(main.ozzie.global_position.z - start, 1.55, 0.25, "leap length")
	check_near(main.ozzie.global_position.y, 0.0, 0.03, "on the tile")


func test_full_flow_retry_and_best_score() -> void:
	var main: Main = boot_game()
	await steps(2)
	var states: Array[int] = []
	main.state_changed.connect(func(next: int) -> void: states.append(next))
	await _play(main)
	main.flow.add_almost()
	main.room.kick_props(main.room.props[0].global_position + Vector3.BACK * 0.1, Vector3.LEFT * 4, 0.5, 1.0)
	main.room.take_biscuit(RoomLayout.biscuit_positions()[0])
	await seconds(0.5)
	await _finish(main)
	check_eq(states, [
		Main.State.OPENING, Main.State.PLAYING, Main.State.FINISHING, Main.State.RECAP,
	] as Array[int], "state order")
	check(main.hud.is_recap_visible(), "recap")
	var best: int = main.last_run["score"]
	check(best >= 150, "score banked")
	check(main.last_run["is_best"], "first run is a best")
	check_eq(main.ozzie_visual.current_clip(), "belly_flop", "proud flop")

	main.press_jump()
	check_eq(main.state, Main.State.RECAP, "a stray early press is ignored")
	await seconds(0.5)
	main.press_jump()
	check_eq(main.state, Main.State.OPENING, "one button retry")
	check_eq(main.flow.score(), 0, "score")
	check_near(main.flow.meter, 0.0, 0.0, "meter")
	check_near(main.time_left, 60.0, 0.0, "clock")
	check_eq(main.director.history.size(), 0, "routes")
	check_eq(main.room.biscuits_left(), 2, "biscuits")
	check(not main.hud.is_recap_visible(), "recap closed")
	await steps(3)
	for prop: RigidBody3D in main.room.props:
		check(prop.displacement() < 0.02, "%s is home" % prop.name)
	await _finish(main)
	while main.state != Main.State.RECAP:
		await steps(1)
	check(not main.last_run["is_best"], "a lower score is not a best")
	check_eq(main.last_run["best"], best, "best is retained")

	var saved: SaveData = SaveData.new()
	saved.path = main.save_data.path
	saved.load_file()
	check_eq(saved.best_score, best, "best is on disk")


func test_pause_freezes_everything() -> void:
	var main: Main = boot_game()
	await steps(2)
	main.set_paused(true)
	check(not get_tree().paused, "the title does not pause")
	await _play(main)
	await seconds(0.5)
	main.set_paused(true)
	var time: float = main.time_left
	var at: Vector3 = main.ozzie.global_position
	var tip: Vector3 = main.laser.tip
	await seconds(1.0)
	check_near(main.time_left, time, 0.0, "clock")
	check(main.ozzie.global_position.is_equal_approx(at), "Ozzie")
	check(main.laser.tip.is_equal_approx(tip), "laser")
	main.set_paused(false)
	await seconds(0.2)
	check(main.time_left < time, "resumes")
	main.set_paused(true)
	main.restart()
	check(not get_tree().paused, "restart unpauses")
	check_eq(main.state, Main.State.OPENING, "and begins again")


func test_keyboard_and_gamepad_events_drive_the_game() -> void:
	var main: Main = boot_game()
	main.read_input = true
	await steps(2)
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	check_eq(main.state, Main.State.OPENING, "Space starts")
	await seconds(1.2)
	place(main, Vector3(1.6, 0, 1.6), Vector3.FORWARD)
	for line: Array in [[KEY_W, 0, -1], [KEY_DOWN, 0, 1], [KEY_A, -1, 0], [KEY_RIGHT, 1, 0]]:
		place(main, Vector3(1.6, 0, 1.6), Vector3.FORWARD)
		_key(line[0], true)
		await seconds(0.25)
		var wanted: Vector3 = main.camera.steer(Vector2(line[1], line[2]))
		check(main.ozzie.velocity.normalized().dot(wanted) > 0.98, "%s steers" % OS.get_keycode_string(line[0]))
		_key(line[0], false)
	for duck: Key in [KEY_SHIFT, KEY_CTRL]:
		_key(duck, true)
		await steps(4)
		check(main.ozzie.is_low, "%s ducks" % OS.get_keycode_string(duck))
		_key(duck, false)
		await seconds(0.4)
	_key(KEY_E, true)
	check(main.ozzie.pounce_timer > 0.0, "E pounces")
	_key(KEY_E, false)
	await seconds(1.0)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(600, 400)
	click.global_position = click.position
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	check(main.ozzie.pounce_timer > 0.0, "left click pounces")
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await seconds(1.0)
	place(main, Vector3(1.6, 0, 1.6), Vector3.FORWARD)
	await steps(3)
	_pad(JOY_BUTTON_A, true)
	await steps(3)
	check(main.ozzie.airborne, "A jumps")
	_pad(JOY_BUTTON_A, false)
	await seconds(0.8)
	_pad(JOY_BUTTON_X, true)
	check(main.ozzie.pounce_timer > 0.0, "X pounces")
	_pad(JOY_BUTTON_X, false)
	_pad(JOY_BUTTON_B, true)
	await seconds(0.3)
	check(main.ozzie.is_low, "B ducks")
	_pad(JOY_BUTTON_B, false)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	check(get_tree().paused, "Esc pauses")
	get_tree().paused = false


func test_every_listed_model_clip_and_cue_loads() -> void:
	var main: Main = boot_game()
	await steps(3)
	check_eq(main.room.fallback_stems, PackedStringArray(), "room models")
	check_eq(main.ozzie_visual.missing_clips(), PackedStringArray(), "Ozzie clips")
	check_eq(main.sound.missing, PackedStringArray(), "audio cues")


func test_plays_without_any_art_or_audio() -> void:
	var main: Main = boot_game(false)
	await steps(3)
	check(main.room.fallback_stems.size() > 5, "stand-ins are used")
	check(main.sound.missing.size() > 5, "silence is noted")
	await _play(main)
	var bot: Bot = Bot.new()
	add_child(bot)
	bot.setup(main)
	await seconds(6.0)
	check(main.flow.trick_total() >= 2, "still plays")
	await _finish(main)
	check_eq(main.state, Main.State.RECAP, "still finishes")


func test_cover_fades_when_it_hides_ozzie() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _play(main)
	place(main, Vector3(-2, 0, -1.3), Vector3.BACK)
	await steps(3)
	main.ozzie.move_input = Vector3.BACK
	while main.ozzie.global_position.z < -0.3:
		await steps(1)
	main.ozzie.move_input = Vector3.ZERO
	main.ozzie.velocity = Vector3.ZERO
	await seconds(0.6)
	check(main.ozzie.is_low, "tucked under the table")
	check(main.room.occluder_amount(&"coffee_table") > 0.9, "table top fades")
	check(main.room.occluder_amount(&"dining_table") < 0.1, "others stay solid")


func test_camera_keeps_both_subjects_in_frame() -> void:
	var main: Main = boot_game()
	await steps(2)
	await _play(main)
	var bot: Bot = Bot.new()
	add_child(bot)
	bot.setup(main)
	await seconds(1.5)
	var screen: Vector2 = main.get_viewport().get_visible_rect().size
	var lost: int = 0
	var frames: int = 0
	for tick: int in 20 * 60:
		await steps(1)
		frames += 1
		for point: Vector3 in [main.ozzie.global_position + Vector3.UP * 0.3, main.laser.tip]:
			if not Rect2(Vector2.ZERO, screen).has_point(main.camera.unproject_position(point)):
				lost += 1
	check(lost <= frames / 50, "off screen in %d of %d ticks" % [lost, frames])


func test_holding_one_key_leaps_the_couch() -> void:
	var main: Main = boot_game()
	main.read_input = true
	await steps(2)
	await _play(main)
	place(main, Vector3(-1.7, 0, -1.3), Vector3.FORWARD)
	# Park the dot, so nothing but the key moves Ozzie.
	main.director.finish(Vector3(-2.0, 0, -4.4))
	var leaps: Array[int] = [0]
	main.ozzie.jumped.connect(func() -> void: leaps[0] += 1)
	_key(KEY_W, true)
	await seconds(1.0)
	_key(KEY_W, false)
	check(leaps[0] >= 1, "W alone leaps")
	check(main.ozzie.global_position.z < -2.8, "onto or over the couch")
	check_eq(main.flow.tricks.get("Couch Leap!", 0) + main.flow.tricks.get("Pillow Hop!", 0), 1, "scored")


func test_recap_score_and_best_climb_together() -> void:
	var main: Main = boot_game()
	await steps(2)
	var stats: Dictionary = {
		"score": 12345, "best": 12345, "is_best": true, "streak": 3.0, "favorite": "",
		"favorite_count": 0, "tricks": 1, "almosts": 0, "bursts": 0,
	}
	var hud: Hud = main.hud
	hud.show_recap(stats)
	var rolling: int = 0
	var agree: bool = true
	var early: bool = false
	for frame: int in 600:
		agree = agree and hud._recap_best.text == "Best " + hud._recap_score.text
		if hud._recap_score.text != "12,345":
			rolling += 1
			early = early or hud._recap_badge.modulate.a > 0.0
		if hud._recap_badge.modulate.a >= 1.0:
			break
		await get_tree().process_frame
	check(rolling > 1, "the score rolls up")
	check(agree, "score and Best always show the same number")
	check(not early, "the badge waits for the final score")
	check_eq(hud._recap_best.text, "Best 12,345", "final best")
	check_near(hud._recap_badge.modulate.a, 1.0, 0.0, "badge is in")

	stats.merge({"score": 200, "is_best": false}, true)
	hud.show_recap(stats)
	check_eq(hud._recap_best.text, "Best 12,345", "an older best is there from the start")
	check(not hud._recap_badge.visible, "no badge")
	await seconds(1.0)
	check_eq(hud._recap_score.text, "200", "its own score")


func test_leaving_the_game_releases_every_sound() -> void:
	var main: Main = boot_game()
	await steps(5)
	var players: Array[Node] = main.sound.get_children()
	players.append(main.sound._hum)
	check(players.size() >= 15, "all players, %d" % players.size())
	remove_child(main)
	for player: Node in players:
		check(player.get(&"stream") == null, "%s lets go of its stream" % player.name)
	check(main.assets._sounds.is_empty(), "sound cache is empty")
	main.free()
