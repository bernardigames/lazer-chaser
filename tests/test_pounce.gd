extends "res://tests/base_test.gd"
## Pounce rules in the real main scene, on synthetic routes. Ticks are stepped
## by hand in tree order, except where a test covers that order itself.
## Expectations come from the tuning resource, so re-tuning does not break them.

const Main: GDScript = preload("res://scripts/main.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const PounceFeedback: GDScript = preload("res://scripts/pounce_feedback.gd")
const RangeRing: GDScript = preload("res://scripts/range_ring.gd")
const Run: GDScript = preload("res://scripts/run.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")
const TICK: float = 1.0 / 60.0
const PREVIEW_TICKS: int = 20
## Slow enough that the dot stays within a few px of its spawn in any test.
const DOT_SPEED: float = 0.06
## Open floor around both, clear of the furniture for any lunge.
const SPAWN: Vector2 = Vector2(200, 400)
const FAR_AWAY: Vector2 = Vector2(700, 440)
## Spawn of every second sweep. Out of range of both, so that a mix-up between
## the caught dot and the next one shows.
const NEXT_SPAWN: Vector2 = Vector2(780, 250)

var _main: Main
var _ozzie: Ozzie
var _sweeps: SweepRunner
var _pounce: Pounce
var _feedback: PounceFeedback
var _ring: RangeRing
var _tuning: Tuning
var _held_keys: Array[Key] = []
var _log: Array[Array] = []


func _exit_tree() -> void:
	for key: Key in _held_keys.duplicate():
		_release(key)
	_send_pad_button(false)


func test_hit_on_the_first_active_tick() -> void:
	await _start(0)
	_ozzie.position = SPAWN + Vector2(0, 30)
	_press_and_step()
	check_eq(_log, [["started", true], ["scored", 1]], "events")
	check_eq(_pounce.score, 1, "score")
	check_eq(_pounce.recovery_ticks_left, 0, "a hit has no recovery")
	check_eq(_sweeps.sweep_index, 1, "the next sweep")
	check(not _sweeps.is_dot_active(), "the caught dot is gone")


func test_range_threshold() -> void:
	await _start()
	# Slack for the dot's own movement on the tested tick.
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_ozzie.position = _sweeps.dot_position + side * (_tuning.pounce_range - 0.01)
		check(_pounce.can_score(), "in range %s" % side)
		_ozzie.position = _sweeps.dot_position + side * (_tuning.pounce_range + 0.01)
		check(not _pounce.can_score(), "out of range %s" % side)
		check(_pounce.can_pounce(), "still able to pounce %s" % side)
	_ozzie.position = Vector2(200, 400 + _tuning.pounce_range)
	(_sweeps.get_node("Dot") as Node2D).position = Vector2(200, 400)
	check(_pounce.can_score(), "exactly at the range")


func test_miss_recovers_for_exactly_the_tuned_ticks() -> void:
	await _start()
	_ozzie.position = FAR_AWAY
	_press_and_step()
	check_eq(_log, [["started", false], ["missed"]], "events")
	check_eq(_pounce.score, 0, "score")
	check_eq(_sweeps.sweep_index, 0, "the sweep goes on")
	check(_sweeps.is_dot_active(), "the dot stays")
	check_eq(_pounce.recovery_ticks_left, _tuning.recovery_ticks, "recovery")
	_log.clear()
	# A fresh press on every tick of recovery is ignored.
	for tick: int in _tuning.recovery_ticks - 1:
		_press_and_step()
	check_eq(_log, [], "events during recovery")
	_press_and_step()
	check_eq(
		_log, [["recovered"], ["started", false], ["missed"]],
		"a press %d ticks after the miss" % _tuning.recovery_ticks
	)


func test_presses_are_never_queued_or_repeated() -> void:
	await _start()
	_ozzie.position = FAR_AWAY
	_hold(KEY_SPACE)
	_step(1)
	_log.clear()
	# As the system does while a key is held.
	for tick: int in _tuning.recovery_ticks + 30:
		_send_key(KEY_SPACE, true, true)
		_step(1)
	check_eq(_log, [["recovered"]], "holding through recovery")
	# The gamepad is a fresh press even while Space is held.
	_send_pad_button(true)
	_step(1)
	check_eq(_log.back(), ["missed"], "another device while holding")
	_log.clear()
	_step(_tuning.recovery_ticks - 1)
	_tap()
	_step(1)
	_step(5)
	check_eq(_log.count(["missed"]), 1, "accepted as soon as recovery ends")


func test_press_during_preview_does_nothing() -> void:
	await _start(PREVIEW_TICKS)
	_ozzie.position = SPAWN + Vector2(0, 30)
	for tick: int in PREVIEW_TICKS:
		_press_and_step()
		check(not _ring.visible, "no ring in preview tick %d" % tick)
	check(_sweeps.is_previewing(), "last preview tick")
	_step(1)
	check(_sweeps.is_dot_active(), "the dot is active")
	check_eq(_log, [], "no attempt was made or queued")
	check(not _ozzie.is_lunging(), "no lunge")
	_press_and_step()
	check_eq(_log, [["started", true], ["scored", 1]], "a press once the dot is active")


func test_furniture_blocks_a_pounce_within_range() -> void:
	# Across the ottoman's top left corner.
	var corner: Vector2 = SHIPPED.ottoman_rect.position
	await _start(0, corner + Vector2(12, -12))
	_ozzie.position = corner + Vector2(-15, 15)
	var distance: float = _ozzie.position.distance_to(_sweeps.dot_position)
	check(distance < _tuning.pounce_range, "within range")
	_step(1)
	check(not _ring.is_ready, "not ready")
	_ozzie.position = corner + Vector2(-15, 15)
	_press_and_step()
	check_eq(_log, [["started", false], ["missed"]], "touching the corner")
	_step(_tuning.recovery_ticks)
	_log.clear()
	_place(corner + Vector2(-16, 14))
	_press_and_step()
	check_eq(_log, [["started", true], ["scored", 1]], "just past the corner")


func test_furniture_fully_between_blocks() -> void:
	var ottoman: Rect2 = Rect2(450, 300, 10, 40)
	await _start(0, Vector2(480, 320), ottoman)
	_ozzie.position = Vector2(435, 320)
	_press_and_step()
	check_eq(_log, [["started", false], ["missed"]], "events")


func test_facing_snaps_and_coinciding_centers_keep_it() -> void:
	await _start()
	for angle: float in [0.0, 1.0, PI, -2.0]:
		_place(SPAWN - Vector2.from_angle(angle) * 200.0)
		_ozzie.facing = Vector2.from_angle(angle + PI)
		_press_and_step()
		check(_ozzie.facing.dot(Vector2.from_angle(angle)) > 0.9999, "facing at %f" % angle)
		_step(_tuning.recovery_ticks)
	_ozzie.position = _sweeps.dot_position
	_ozzie.facing = Vector2.UP
	_tap()
	# Only the test itself, since the dot would move away first.
	_pounce._physics_process(TICK)
	check_eq(_pounce.score, 1, "a hit at the dot's center")
	check_eq(_ozzie.facing, Vector2.UP, "facing with coinciding centers")


func test_miss_lunge_locks_steering_and_brake() -> void:
	await _start()
	_check_lunge(FAR_AWAY, _tuning.lunge_miss_speed)
	check_eq(_pounce.score, 0, "missed")


func test_hit_lunge_locks_steering_and_brake() -> void:
	await _start()
	_check_lunge(SPAWN + Vector2(40, 0), _tuning.lunge_hit_speed)
	check_eq(_pounce.score, 1, "hit")


func test_lunge_slides_along_furniture() -> void:
	# The dot is far to the east and a little north, so the lunge presses into
	# the couch front.
	await _start(0, Vector2(890, 90))
	var contact_y: float = _tuning.couch_rect.end.y + _tuning.collision_radius
	_place(Vector2(_tuning.couch_rect.position.x + 60.0, contact_y + 1.0))
	_press_and_step()
	check_eq(_log, [["started", false], ["missed"]], "events")
	var from: Vector2 = _ozzie.position
	var aim: Vector2 = _ozzie.facing
	check(aim.y < -0.1, "aims into the couch")
	_step(_tuning.lunge_ticks)
	check(absf(_ozzie.position.y - contact_y) < 0.2, "slides in contact with the couch")
	var along: float = aim.x * _tuning.lunge_miss_speed
	var moved: float = _ozzie.position.x - from.x
	check(absf(moved - along * _tuning.lunge_ticks * TICK) < 0.5, "slid %f px" % moved)
	check(_ozzie.velocity.distance_to(Vector2(along, 0)) < 0.5, "adjusted velocity")
	check_eq(_ozzie.facing, aim, "facing stays latched")


func test_lunge_never_scores_again() -> void:
	# The dot spawns next to Ozzie again at once, well within the lunge.
	await _start(0, SPAWN, SHIPPED.ottoman_rect, SPAWN)
	_ozzie.position = SPAWN + Vector2(0, 20)
	_press_and_step()
	check_eq(_pounce.score, 1, "score")
	for tick: int in _tuning.lunge_ticks - 1:
		_press_and_step()
		check(_sweeps.is_dot_active(), "the next dot is live")
		check(not _ring.is_ready, "not ready mid-lunge")
	check_eq(_pounce.score, 1, "score at the end of the lunge")
	check_eq(_log.size(), 2, "no further events")


func test_miss_lunge_through_the_dot_does_not_score() -> void:
	await _start()
	_place(SPAWN + Vector2(_tuning.pounce_range + 2.0, 0))
	_press_and_step()
	_step(_tuning.lunge_ticks)
	check(_ozzie.position.distance_to(_sweeps.dot_position) < _tuning.pounce_range, "in range now")
	check_eq(_pounce.score, 0, "score")


func test_last_point_wins_and_freezes_play() -> void:
	await _start()
	for point: int in _tuning.points_to_win:
		check(not _pounce.has_won(), "not won with %d points" % point)
		check_eq(_sweeps.sweep_index, point, "sweep for point %d" % (point + 1))
		_place(_sweeps.dot_position + Vector2(30, 0))
		_log.clear()
		_press_and_step()
		if point < _tuning.points_to_win - 1:
			check_eq(_log, [["started", true], ["scored", point + 1]], "point %d" % (point + 1))
			check(_sweeps.is_previewing(), "previews the sweep after point %d" % (point + 1))
			_step(PREVIEW_TICKS + 1)
	var total: int = _tuning.points_to_win
	check_eq(_log, [["started", true], ["scored", total], ["won"]], "winning events")
	check(not _sweeps.is_dot_active() and not _sweeps.is_previewing(), "sweeps stopped")
	check_eq(_sweeps.sweep_index, total - 1, "no wrap to the first sweep")
	check(not _ring.visible, "no ring")

	# `won` came on the scoring tick. The halt comes on the last lunge tick.
	var from: Vector2 = _ozzie.position
	_step(_tuning.lunge_ticks - 1)
	check(_ozzie.is_lunging() and not _ozzie.is_halted, "still lunging one tick before the halt")
	_step(1)
	check(_ozzie.is_halted, "halted after %d ticks" % _tuning.lunge_ticks)
	var lunged: float = from.distance_to(_ozzie.position)
	var expected: float = _tuning.lunge_hit_speed * _tuning.lunge_ticks * TICK
	check(absf(lunged - expected) < 0.01, "finishes the lunge, moved %f" % lunged)
	check_eq(_ozzie.velocity, Vector2.ZERO, "halts")
	_check_visuals(false, OzzieVisual.Pose.WIN, "after the lunge")

	var halted_at: Vector2 = _ozzie.position
	_hold(KEY_D)
	_tap_key(Main.DEBUG_NEXT_SWEEP_KEY)
	for tick: int in 60:
		_press_and_step()
	check_eq(_ozzie.position, halted_at, "ignores steering")
	check(not _sweeps.is_dot_active() and not _sweeps.is_previewing(), "stays stopped")
	check_eq(_log.size(), 3, "no further events")
	check_eq(_pounce.score, total, "final score")


func test_new_preview_clears_recovery() -> void:
	await _start()
	_place(FAR_AWAY)
	_press_and_step()
	_log.clear()
	_sweeps.advance_sweep()
	check_eq(_pounce.recovery_ticks_left, 0, "recovery")
	check_eq(_log, [["recovered"]], "events")
	_step(_tuning.recovery_ticks)
	check_eq(_log, [["recovered"]], "recovery ends once")


func test_new_sweep_without_preview_clears_recovery() -> void:
	await _start(0)
	_place(FAR_AWAY)
	_press_and_step()
	_log.clear()
	_sweeps.advance_sweep()
	_press_and_step()
	check_eq(_log, [["recovered"]], "a press during the lunge is still ignored")
	_step(_tuning.lunge_ticks)
	_press_and_step()
	check_eq(_log.back(), ["missed"], "can pounce once the lunge is over")


func test_ring_and_pose_follow_the_state() -> void:
	await _start()
	_place(FAR_AWAY)
	_step(1)
	_check_visuals(false, OzzieVisual.Pose.RUN, "far away")
	check_eq(_ring.position, _ozzie.position, "ring center")
	_press_and_step()
	_check_visuals(false, OzzieVisual.Pose.STRETCH, "missing")
	_place(SPAWN + Vector2(30, 0))
	_step(_tuning.lunge_ticks)
	_check_visuals(false, OzzieVisual.Pose.SPLAY, "recovering in range")
	_step(_tuning.recovery_ticks - _tuning.lunge_ticks - 1)
	_check_visuals(false, OzzieVisual.Pose.SPLAY, "last recovery tick")
	_step(1)
	_check_visuals(true, OzzieVisual.Pose.RUN, "recovered in range")
	check(_ring.visible, "ring during the sweep")
	_press_and_step()
	check_eq(_pounce.score, 1, "a ready ring scores")
	check(not _ring.visible, "ring in preview")


func test_feedback_shows_at_the_right_place_and_ends() -> void:
	await _start()
	var label: Label = _feedback.get_node("Label")
	check(not label.visible, "hidden at first")
	_place(FAR_AWAY)
	_press_and_step()
	check_eq(label.text, "Miss!", "miss text")
	_check_label_above(label, _ozzie.position)
	_step(_tuning.feedback_ticks - 1)
	check(label.visible, "miss text on its last tick")
	_step(1)
	check(not label.visible, "miss text is brief")

	_place(SPAWN + Vector2(30, 0))
	_step(_tuning.recovery_ticks)
	_place(SPAWN + Vector2(30, 0))
	_press_and_step()
	check_eq(label.text, "Almost!", "hit text")
	# Not at the next sweep's spawn, where the runner's dot already is.
	check_eq(_sweeps.dot_position, NEXT_SPAWN, "the runner's dot after the hit")
	check(_pounce.target_position.distance_to(SPAWN) < 1.0, "position of the caught dot")
	_check_label_above(label, _pounce.target_position)
	check_eq(_feedback._ripple_center, _pounce.target_position, "ripple center")
	_step(_tuning.ripple_ticks - 1)
	check(_feedback._ripple_ticks_left > 0, "ripple on its last tick")
	_step(1)
	check_eq(_feedback._ripple_ticks_left, 0, "the ripple is over")
	_step(_tuning.feedback_ticks - _tuning.ripple_ticks - 1)
	check(label.visible, "hit text on its last tick")
	_step(1)
	check(not label.visible, "hit text is brief")


func test_pausing_drops_an_unread_press() -> void:
	await _start()
	_place(FAR_AWAY)
	_tap()
	_pounce.notification(NOTIFICATION_PAUSED)
	_step(1)
	check_eq(_log, [], "events")


func test_real_loop_tests_after_movement() -> void:
	await _start()
	var ozzie_order: int = _ozzie.get_index()
	check(ozzie_order < _pounce.get_index(), "Ozzie moves before the test")
	check(_sweeps.get_index() < _pounce.get_index(), "the dot moves before the test")
	check(_ring.get_index() < ozzie_order, "the ring is drawn below Ozzie")
	_place(SPAWN + Vector2(30, 0))
	for node: Node in [_ozzie, _sweeps, _feedback, _pounce]:
		check_eq(node.process_physics_priority, 0, "priority of %s" % node.name)
		node.set_physics_process(true)
	_tap()
	for tick: int in 3:
		await get_tree().physics_frame
	check_eq(_log, [["started", true], ["scored", 1]], "events")


## Starts the main scene with one looping route per point, alternating between
## `spawn` and `next_spawn`, and stops its physics loop. With a preview, steps
## to the first active tick unless `preview` is given.
func _start(
	preview: int = -1,
	spawn: Vector2 = SPAWN,
	ottoman: Rect2 = SHIPPED.ottoman_rect,
	next_spawn: Vector2 = NEXT_SPAWN
) -> void:
	_tuning = SHIPPED.duplicate()
	_tuning.ottoman_rect = ottoman
	var sweeps: Array[Sweep] = []
	for point: int in _tuning.points_to_win:
		var from: Vector2 = spawn if point % 2 == 0 else next_spawn
		var sweep: Sweep = Sweep.new()
		sweep.waypoints = [from, from + Vector2(10, 0)]
		sweep.speed = DOT_SPEED
		sweep.dwell_ticks = [0, 0]
		sweep.preview_ticks = PREVIEW_TICKS if preview < 0 else preview
		sweeps.append(sweep)
	_tuning.sweeps = sweeps

	_main = MAIN_SCENE.instantiate()
	_ozzie = _main.get_node("Ozzie")
	_sweeps = _main.get_node("Sweeps")
	_pounce = _main.get_node("Pounce")
	_feedback = _main.get_node("PounceFeedback")
	_ring = _main.get_node("RangeRing")
	for node: Node in [
		_main, _main.get_node("Room"), _ozzie, _ozzie.get_node("SteeringInput"),
		_sweeps, _sweeps.get_node("Dot"), _pounce, _feedback, _ring, _main.get_node("Run"),
	]:
		node.set("tuning", _tuning)
	add_child(_main)
	# The run is never stepped here, so no result panel opens.
	var run: Run = _main.get_node("Run")
	for node: Node in [_ozzie, _sweeps, _feedback, _pounce, run]:
		node.set_physics_process(false)
	run.start_run()
	_pounce.pounce_started.connect(func(hit: bool) -> void: _log.append(["started", hit]))
	_pounce.point_scored.connect(func(total: int) -> void: _log.append(["scored", total]))
	_pounce.pounce_missed.connect(func() -> void: _log.append(["missed"]))
	_pounce.recovery_finished.connect(func() -> void: _log.append(["recovered"]))
	_pounce.won.connect(func() -> void: _log.append(["won"]))
	# Let the physics server register the new bodies.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if preview < 0:
		_step(PREVIEW_TICKS + 1)


func _step(ticks: int) -> void:
	for tick: int in ticks:
		for node: Node in [_ozzie, _sweeps, _feedback, _pounce]:
			node._physics_process(TICK)


func _place(where: Vector2) -> void:
	_ozzie.position = where
	_ozzie.velocity = Vector2.ZERO


func _tap() -> void:
	_tap_key(KEY_SPACE)


func _tap_key(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


func _press_and_step() -> void:
	_tap()
	_step(1)


func _hold(key: Key) -> void:
	_held_keys.append(key)
	_send_key(key, true)


func _release(key: Key) -> void:
	_held_keys.erase(key)
	_send_key(key, false)


func _send_key(key: Key, pressed: bool, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _send_pad_button(pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Pounces toward the dot to the west while steering southeast and braking.
func _check_lunge(from: Vector2, speed: float) -> void:
	_place(from)
	_press_and_step()
	_hold(KEY_D)
	_hold(KEY_S)
	_hold(KEY_SHIFT)
	var start: Vector2 = _ozzie.position
	var aim: Vector2 = _ozzie.facing
	check(aim.x < -0.9, "faces the dot")
	for tick: int in _tuning.lunge_ticks:
		check(_ozzie.is_lunging(), "lunging before tick %d" % (tick + 1))
		_step(1)
		var expected: Vector2 = start + aim * speed * TICK * (tick + 1)
		check(_ozzie.position.distance_to(expected) < 0.01, "path on tick %d" % (tick + 1))
		check_eq(_ozzie.facing, aim, "facing on tick %d" % (tick + 1))
	check(not _ozzie.is_lunging(), "the lunge is over")
	check(absf(_ozzie.velocity.length() - speed) < 0.01, "speed on the last lunge tick")
	_step(1)
	# Brake and steering act again, starting from the lunge's velocity.
	var target: Vector2 = Vector2(1, 1).normalized() * _tuning.brake_speed
	var resumed: Vector2 = (aim * speed).move_toward(target, _tuning.brake_acceleration * TICK)
	check(_ozzie.velocity.distance_to(resumed) < 0.01, "velocity after the lunge")


func _check_visuals(is_ready: bool, pose: OzzieVisual.Pose, label: String) -> void:
	check_eq(_ring.is_ready, is_ready, "%s: ring ready" % label)
	var visual: OzzieVisual = _ozzie.get_node("Visual")
	check_eq(int(visual.pose), int(pose), "%s: pose" % label)


func _check_label_above(label: Label, spot: Vector2) -> void:
	check(label.visible, "'%s' is visible" % label.text)
	check(absf(label.get_rect().get_center().x - spot.x) <= 1.0, "'%s' is centered" % label.text)
	check(label.get_rect().end.y < spot.y, "'%s' is above its spot" % label.text)
