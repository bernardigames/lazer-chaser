extends "res://tests/base_test.gd"
## Plays whole 60 second runs with a scripted player.

const Bot: GDScript = preload("res://tests/bot_player.gd")


## What the last run looked like, tick by tick.
var _longest_still: int = 0
var _buttons_used: bool = false
var _prompts: Dictionary[StringName, bool] = {}
## Optional listener for the tricks of the next run.
var _count_families: Callable


func _run_with(settings: Dictionary) -> Main:
	var main: Main = boot_game()
	await steps(2)
	seed_chase(main, settings.get("seed", 5))
	var bot: Bot = Bot.new()
	add_child(bot)
	bot.setup(main)
	bot.use_pounce = settings.get("pounce", true)
	bot.keyboard = settings.get("keyboard", false)
	bot.use_jump = settings.get("jump", true)
	_longest_still = 0
	var still: int = 0
	if _count_families.is_valid():
		main.tricks.trick.connect(_count_families)
	main.press_jump()
	for tick: int in 70 * 60:
		await steps(1)
		if main.state == Main.State.RECAP:
			break
		if main.state != Main.State.PLAYING:
			continue
		var pushing: bool = main.ozzie.move_input.length() > 0.5 and not main.ozzie.airborne
		still = still + 1 if pushing and main.ozzie.horizontal_speed() < 0.5 else 0
		_longest_still = maxi(_longest_still, still)
		_prompts[main.hud.prompt_action()] = true
		_buttons_used = _buttons_used or main.ozzie.duck_held or main.ozzie._jump_buffer > 0.0
	print("      run %s -> %s, %d set pieces, %d rescues" % [
		settings, main.last_run, main.director.history.size(), main.ozzie.recoveries,
	])
	check_eq(main.state, Main.State.RECAP, "reached the recap")
	check_eq(main.ozzie.recoveries, 0, "never got stuck")
	return main


func test_a_keen_player_has_a_great_run() -> void:
	var main: Main = await _run_with({"seed": 5})
	check(main.last_run["tricks"] >= 20, "plenty of tricks")
	check(main.last_run["bursts"] >= 2, "earns Zoomies")
	check(main.last_run["almosts"] >= 3, "gets some almosts")


func test_eight_way_keyboard_steering_keeps_up() -> void:
	var main: Main = await _run_with({"seed": 6, "keyboard": true})
	check(main.last_run["tricks"] >= 14, "tricks on a keyboard")
	check(main.last_run["bursts"] >= 1, "Zoomies on a keyboard")


func test_a_minute_without_pouncing_still_feels_like_a_win() -> void:
	var main: Main = await _run_with({"seed": 7, "pounce": false})
	check_eq(main.last_run["almosts"], 0, "no pounces")
	check(main.last_run["score"] > 1500, "a proud score anyway")
	check(main.last_run["bursts"] >= 1, "and Zoomies")


## Steering is all a player needs: no jump, no duck, not even a pounce.
func _steer_only(settings: Dictionary) -> void:
	settings["jump"] = false
	settings["pounce"] = false
	var families: Dictionary[int, int] = {1: 0, 2: 0, 3: 0}
	_count_families = func(family: int, _label: String, _id: StringName) -> void:
		families[family] += 1
	var main: Main = await _run_with(settings)
	print("      over %d, under %d, around %d, longest standstill %d ticks" % [
		families[1], families[2], families[3], _longest_still,
	])
	check(not _buttons_used, "never pressed jump or duck")
	check(families[RoomLayout.Family.OVER] >= 6, "goes over things, %d" % families[1])
	check(families[RoomLayout.Family.UNDER] >= 5, "goes under things, %d" % families[2])
	check(main.last_run["score"] > 5000, "a proud score")
	check(main.last_run["bursts"] >= 2, "earns Zoomies")
	check(_longest_still < 15, "no stuck spots, longest %d ticks" % _longest_still)
	check(not _prompts.has(&"jump") and not _prompts.has(&"duck"), "no nagging about buttons")


func test_steering_alone_plays_the_whole_minute() -> void:
	await _steer_only({"seed": 8})


func test_steering_alone_on_a_keyboard_plays_the_whole_minute() -> void:
	await _steer_only({"seed": 9, "keyboard": true})
