extends "res://tests/base_test.gd"
## Sweep timing, cues and API. Ticks are stepped by hand. Timing is checked on
## small synthetic routes and on the shipped ones, whose expectations are
## computed from the data so that new routes need no test changes.

const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Main: GDScript = preload("res://scripts/main.gd")
const SWEEPS_SCENE: PackedScene = preload("res://scenes/sweeps.tscn")
const Run: GDScript = preload("res://scripts/run.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")
const TICK: float = 1.0 / 60.0
const A: Vector2 = Vector2(100, 400)
const B: Vector2 = Vector2(200, 400)
const C: Vector2 = Vector2(200, 460)

var _runner: SweepRunner
var _log: Array[Array] = []


func test_preview_lasts_exactly_and_shows_only_the_diamond() -> void:
	_start([_make_sweep([A, B], 300.0, [0, 0], 5)])
	# Visible before the first tick, then for the 5 preview ticks.
	for tick: int in 6:
		check(_runner.is_previewing(), "previewing after %d ticks" % tick)
		check(not _runner.is_dot_active(), "no active dot after %d ticks" % tick)
		check_eq(_runner.dot_position, A, "position in preview")
		_check_cues(false, false, true)
		if tick < 5:
			_step(1)
	check_eq((_runner.get_node("Diamond") as Node2D).position, A, "diamond position")
	check_eq(_log, [], "no events before the dot appears")
	_step(1)
	check(_runner.is_dot_active(), "active on the tick after the preview")
	check_eq(_runner.dot_position, A + Vector2(5, 0), "the first active tick moves")
	_check_cues(true, true, false)
	check_eq(_log, [["started", 0]], "events on the first active tick")


func test_zero_preview_moves_on_first_tick() -> void:
	_start([_make_sweep([A, B], 300.0, [0, 0], 0)])
	_step(1)
	check_eq(_runner.dot_position, A + Vector2(5, 0), "first tick")


func test_zero_preview_is_never_a_preview() -> void:
	var sweep: Sweep = _make_sweep([A, B], 300.0, [0, 0], 0)
	_start([sweep, sweep])
	for index: int in 2:
		check_eq(_runner.sweep_index, index, "sweep index")
		check(not _runner.is_previewing(), "sweep %d is not previewing" % index)
		check(not _runner.is_dot_active(), "sweep %d has no dot before its first tick" % index)
		_check_cues(false, false, false)
		_step(1)
		_check_cues(true, true, false)
		check_eq(_runner.dot_position, A + Vector2(5, 0), "sweep %d first tick" % index)
		_runner.advance_sweep()
	check_eq(
		_log, [["started", 0], ["finished", 0], ["started", 1], ["finished", 1]], "no preview events"
	)
	# Connected before entering the tree, to see the opening sweep too.
	var opening: SweepRunner = SWEEPS_SCENE.instantiate()
	opening.tuning = _runner.tuning
	opening.preview_started.connect(func(index: int) -> void: _log.append(["preview", index]))
	add_child(opening)
	check(not _log.has(["preview", 0]), "no preview event on ready")


func test_dot_position_is_zero_before_ready() -> void:
	var runner: SweepRunner = SWEEPS_SCENE.instantiate()
	check_eq(runner.dot_position, Vector2.ZERO, "position outside the tree")
	add_child(runner)
	check_eq(runner.dot_position, SHIPPED.sweeps[0].waypoints[0], "position when ready")


func test_travel_and_dwell_are_tick_exact() -> void:
	# 5 px per tick: 100 px take 20 ticks, 60 px take 12.
	_start([_make_sweep([A, B, C], 300.0, [2, 3, 0], 0)])
	_step(19)
	check_eq(_runner.dot_position, Vector2(195, 400), "one tick before arrival")
	check(not _runner.is_dwelling(), "not dwelling before arrival")
	_step(1)
	check_eq(_runner.dot_position, B, "arrival on tick 20")
	check_eq(_log, [["started", 0], ["dwell", 1, 3]], "dwell event on arrival")
	for tick: int in 3:
		check(_runner.is_dwelling(), "dwelling after %d dwell ticks" % tick)
		_step(1)
		check_eq(_runner.dot_position, B, "dwell tick %d" % (tick + 1))
	_step(1)
	check_eq(_runner.dot_position, B + Vector2(0, 5), "departs after the last dwell tick")
	_step(11)
	check_eq(_runner.dot_position, C, "arrival after 12 travel ticks")
	check(not _runner.is_dwelling(), "a dwell of 0 is no dwell")
	_step(1)
	check(_runner.dot_position != C, "a dwell of 0 departs on the next tick")


func test_overshoot_is_discarded() -> void:
	# 102 px at 5 px per tick arrive on tick 21, with 3 px left over.
	_start([_make_sweep([A, A + Vector2(102, 0)], 300.0, [0, 0], 0)])
	_step(21)
	check_eq(_runner.dot_position, A + Vector2(102, 0), "snaps to the waypoint")
	_step(1)
	check_eq(_runner.dot_position, A + Vector2(97, 0), "next segment starts fresh")


func test_route_loops_with_the_spawn_dwell() -> void:
	_start([_make_sweep([A, B], 300.0, [2, 3], 0)])
	_step(20 + 3 + 20)
	check_eq(_runner.dot_position, A, "back at the spawn")
	check_eq(_log.back(), ["dwell", 0, 2], "dwell at the spawn")
	_step(2)
	check_eq(_runner.dot_position, A, "still dwelling")
	_step(1)
	check_eq(_runner.dot_position, A + Vector2(5, 0), "second lap")
	check_eq(_runner.sweep_index, 0, "looping stays on the same sweep")


func test_segment_speeds_override_the_sweep_speed() -> void:
	var sweep: Sweep = _make_sweep([A, B], 300.0, [0, 0], 0)
	sweep.segment_speeds = [600.0, 120.0]
	_start([sweep])
	_step(9)
	check_eq(_runner.dot_position, A + Vector2(90, 0), "10 px per tick out")
	_step(2)
	check_eq(_runner.dot_position, B - Vector2(2, 0), "2 px per tick back")


func test_shipped_routes_arrive_on_schedule() -> void:
	_start(SHIPPED.sweeps)
	for index: int in SHIPPED.sweeps.size():
		var sweep: Sweep = SHIPPED.sweeps[index]
		check_eq(_runner.sweep_index, index, "sweep order")
		_step(sweep.preview_ticks)
		check_eq(_runner.is_previewing(), sweep.preview_ticks > 0, "sweep %d preview" % (index + 1))
		# Two laps, to catch drift and the loop segment.
		for from: int in sweep.waypoints.size() * 2:
			from %= sweep.waypoints.size()
			var to: int = sweep.get_next_index(from)
			var length: float = sweep.waypoints[from].distance_to(sweep.waypoints[to])
			var ticks: int = ceili(length / (sweep.get_segment_speed(from) * TICK) - 0.0001)
			var label: String = "sweep %d waypoint %d" % [index + 1, to + 1]
			_step(ticks - 1)
			check(_runner.dot_position != sweep.waypoints[to], "%s reached early" % label)
			_step(1)
			check_eq(_runner.dot_position, sweep.waypoints[to], label)
			_step(sweep.dwell_ticks[to])
			check_eq(_runner.dot_position, sweep.waypoints[to], "%s dwell" % label)
		_runner.advance_sweep()


func test_chevron_marks_destination_then_following_waypoint() -> void:
	_start([_make_sweep([A, B, C], 300.0, [0, 3, 0], 0)])
	_step(1)
	_check_chevron(B, 0.0, "travelling")
	_step(13)
	check(_get_cue("Chevron").visible, "visible at 30 px")
	_step(1)
	check(not _get_cue("Chevron").visible, "hidden at 25 px")
	_step(5)
	check(_runner.is_dwelling(), "dwelling at B")
	_check_chevron(C, PI / 2.0, "dwelling")
	_step(4)
	_check_chevron(C, PI / 2.0, "after departing")


func test_chevron_hides_at_exactly_the_threshold() -> void:
	# 4 px per tick, so the dot passes 32 px and then exactly 28 px.
	_start([_make_sweep([A, B], 240.0, [0, 0], 0)])
	_step(17)
	check(_get_cue("Chevron").visible, "visible at 32 px")
	_step(1)
	check_eq(_runner.dot_position.distance_to(B), 28.0, "distance")
	check(not _get_cue("Chevron").visible, "hidden at 28 px")


func test_advance_ends_the_sweep_and_previews_the_next() -> void:
	var second: Sweep = _make_sweep([C, A], 300.0, [0, 0], 4)
	_start([_make_sweep([A, B], 300.0, [9, 9], 0), second])
	_step(22)
	check(_runner.is_dwelling(), "advancing mid-dwell")
	_log.clear()
	_runner.advance_sweep()
	check_eq(_log, [["finished", 0], ["preview", 1]], "events")
	check_eq(_runner.sweep_index, 1, "sweep index")
	check_eq(_runner.dot_position, C, "next spawn")
	check(not _runner.is_dwelling(), "dwell is cleared")
	_check_cues(false, false, true)
	_step(4)
	check(_runner.is_previewing(), "still previewing on the last preview tick")
	_step(1)
	check(_runner.is_dot_active(), "next dot is active")
	check_eq(_log.back(), ["started", 1], "start event")
	_runner.advance_sweep()
	check_eq(_runner.sweep_index, 0, "wraps after the last sweep")


func test_advance_during_preview_skips_without_finishing() -> void:
	var sweep: Sweep = _make_sweep([A, B], 300.0, [0, 0], 5)
	_start([sweep, sweep])
	_step(3)
	_runner.advance_sweep()
	check_eq(_log, [["preview", 1]], "a sweep that never started does not finish")
	_step(5)
	check(_runner.is_previewing(), "the new preview has its full length")


func test_stop_and_restart() -> void:
	var sweep: Sweep = _make_sweep([A, B], 300.0, [0, 0], 2)
	_start([sweep, sweep])
	_runner.advance_sweep()
	_step(10)
	_log.clear()
	_runner.stop()
	_runner.stop()
	check_eq(_log, [["finished", 1]], "finishes once")
	_step(10)
	check(not _runner.is_dot_active() and not _runner.is_previewing(), "stays stopped")
	_check_cues(false, false, false)
	_runner.restart()
	check_eq(_runner.sweep_index, 0, "restarts at the first sweep")
	check_eq(_runner.dot_position, A, "restarts at the spawn")
	_check_cues(false, false, true)
	_step(3)
	check_eq(_runner.dot_position, A + Vector2(5, 0), "restarts with a fresh route")


func test_main_scene_runs_all_sweeps_with_the_debug_key() -> void:
	var main: Main = MAIN_SCENE.instantiate()
	add_child(main)
	_runner = main.get_node("Sweeps")
	_runner.set_physics_process(false)
	var run: Run = main.get_node("Run")
	run.start_run()
	for index: int in _runner.tuning.sweeps.size():
		check_eq(_runner.sweep_index, index, "sweep index")
		_step(_runner.tuning.sweeps[index].preview_ticks + 1)
		check(_runner.is_dot_active(), "sweep %d is active" % (index + 1))
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = Main.DEBUG_NEXT_SWEEP_KEY
		event.pressed = true
		get_viewport().push_input(event)
	check_eq(_runner.sweep_index, 0, "wraps to the first sweep")


func test_physics_loop_drives_the_dot() -> void:
	_start([_make_sweep([A, B], 60.0, [0, 0], 0)])
	_runner.set_physics_process(true)
	for tick: int in 10:
		await get_tree().physics_frame
	var ticks: float = _runner.dot_position.x - A.x
	check(ticks >= 9.0 and ticks <= 10.0, "1 px per tick, moved %f px in 10" % ticks)


func _make_sweep(
	waypoints: PackedVector2Array, speed: float, dwells: PackedInt32Array, preview: int
) -> Sweep:
	var sweep: Sweep = Sweep.new()
	sweep.waypoints = waypoints
	sweep.speed = speed
	sweep.dwell_ticks = dwells
	sweep.preview_ticks = preview
	return sweep


func _start(sweeps: Array[Sweep]) -> void:
	var tuning: Tuning = SHIPPED.duplicate()
	tuning.sweeps = sweeps
	tuning.chevron_hide_distance = 28.0
	_runner = SWEEPS_SCENE.instantiate()
	_runner.tuning = tuning
	add_child(_runner)
	_runner.set_physics_process(false)
	_runner.preview_started.connect(func(index: int) -> void: _log.append(["preview", index]))
	_runner.sweep_started.connect(func(index: int) -> void: _log.append(["started", index]))
	_runner.sweep_finished.connect(func(index: int) -> void: _log.append(["finished", index]))
	_runner.dwell_started.connect(
		func(index: int, ticks: int) -> void: _log.append(["dwell", index, ticks])
	)


func _step(ticks: int) -> void:
	for tick: int in ticks:
		_runner._physics_process(TICK)


func _get_cue(cue_name: String) -> Node2D:
	return _runner.get_node(cue_name)


func _check_cues(dot: bool, chevron: bool, diamond: bool) -> void:
	check_eq(_get_cue("Dot").visible, dot, "dot visible")
	check_eq(_get_cue("Chevron").visible, chevron, "chevron visible")
	check_eq(_get_cue("Diamond").visible, diamond, "diamond visible")


func _check_chevron(where: Vector2, angle: float, label: String) -> void:
	check(_get_cue("Chevron").visible, "%s: chevron visible" % label)
	check_eq(_get_cue("Chevron").position, where, "%s: chevron position" % label)
	check(is_equal_approx(_get_cue("Chevron").rotation, angle), "%s: chevron angle" % label)
