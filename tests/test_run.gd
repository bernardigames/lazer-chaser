extends "res://tests/base_test.gd"
## Run flow in the real main scene: title, play, pause, both results and retry,
## driven by real input events. Ticks are stepped by hand in tree order.

const ActiveInput: GDScript = preload("res://scripts/active_input.gd")
const AudioCues: GDScript = preload("res://scripts/audio_cues.gd")
const DashedStyleBox: GDScript = preload("res://scripts/dashed_style_box.gd")
const Hud: GDScript = preload("res://scripts/hud.gd")
const InputGlyph: GDScript = preload("res://scripts/input_glyph.gd")
const Main: GDScript = preload("res://scripts/main.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")
const Panels: GDScript = preload("res://scripts/panels.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const PounceFeedback: GDScript = preload("res://scripts/pounce_feedback.gd")
const RangeRing: GDScript = preload("res://scripts/range_ring.gd")
const Run: GDScript = preload("res://scripts/run.gd")
const SteeringInput: GDScript = preload("res://scripts/steering_input.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")
const TICK: float = 1.0 / 60.0

var _main: Main
var _run: Run
var _ozzie: Ozzie
var _sweeps: SweepRunner
var _pounce: Pounce
var _feedback: PounceFeedback
var _hud: Hud
var _panels: Panels
var _input_tracker: ActiveInput
var _audio: AudioCues
var _cues: PackedStringArray = []
var _held_keys: Array[Key] = []


func _exit_tree() -> void:
	for key: Key in _held_keys.duplicate():
		_send_key(key, false)
	_send_pad(JOY_BUTTON_A, false)
	_send_pad(JOY_BUTTON_START, false)
	_send_stick(0.0)
	get_tree().paused = false


func test_title_waits_for_the_player() -> void:
	await _open()
	_check_panel("StartPanel", "StartButton")
	_step(120)
	_tap(KEY_ESCAPE)
	check_eq(_run.state, Run.State.TITLE, "state")
	check_eq(_run.ticks_left, SHIPPED.run_ticks, "clock")
	check_eq(_get_text("Clock"), "45", "clock text")
	check_eq(_get_text("Center/State"), "", "no pounce state")
	check(not _sweeps.is_dot_active() and not _sweeps.is_previewing(), "no dot")
	_hold(KEY_D)
	_step(10)
	check_eq(_ozzie.position, SHIPPED.start_position, "Ozzie waits")
	check_eq(_cues, PackedStringArray(), "silent before the first press")


func test_start_with_each_device() -> void:
	for device: String in ["space", "gamepad", "mouse"]:
		await _open()
		_confirm(device)
		check_eq(_run.state, Run.State.PLAYING, "%s starts" % device)
		check(not _panels.visible, "%s closes the panel" % device)
		_step(1)
		check(_sweeps.is_dot_active(), "%s: the dot moves on tick 1" % device)
		check_eq(_run.ticks_left, SHIPPED.run_ticks - 1, "%s: the clock runs" % device)
		check(not _ozzie.is_lunging(), "%s: the press does not pounce" % device)
		check_eq(_ozzie.velocity, Vector2.ZERO, "%s: the press does not steer" % device)
		_main.free()


func test_held_confirm_acts_on_release_only() -> void:
	await _open()
	_send_key(KEY_SPACE, true)
	_step(5)
	check_eq(_run.state, Run.State.TITLE, "still held")
	_send_key(KEY_SPACE, false)
	check_eq(_run.state, Run.State.PLAYING, "released")
	_step(5)
	check_eq(_pounce.recovery_ticks_left, 0, "no pounce")


func test_pause_and_resume_with_each_device() -> void:
	await _open_and_start()
	for device: String in ["space", "gamepad", "mouse"]:
		_tap(KEY_ESCAPE)
		check_eq(_run.state, Run.State.PAUSED, "Esc pauses")
		check(get_tree().paused, "the tree is paused")
		_check_panel("PausePanel", "ResumeButton")
		_confirm(device)
		check_eq(_run.state, Run.State.PLAYING, "%s resumes" % device)
		check(not get_tree().paused, "%s unpauses the tree" % device)
		_step(1)
		check(not _ozzie.is_lunging(), "%s: the press does not pounce" % device)
		check_eq(_ozzie.velocity, Vector2.ZERO, "%s: the press does not steer" % device)
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	check_eq(_run.state, Run.State.PLAYING, "Esc resumes")
	_tap_pad(JOY_BUTTON_START)
	check_eq(_run.state, Run.State.PAUSED, "Start pauses")
	_tap_pad(JOY_BUTTON_START)
	check_eq(_run.state, Run.State.PLAYING, "Start resumes")


func test_pause_in_a_dwell() -> void:
	await _open_and_start()
	_step_until(func() -> bool: return _sweeps.is_dwelling())
	_step(4)
	await _check_pause_keeps_everything("dwell")
	var left: int = _sweeps._dwell_ticks_left
	check(left > 0, "paused mid-dwell")
	var spot: Vector2 = _sweeps.dot_position
	_step(left)
	check_eq(_sweeps.dot_position, spot, "dwells for the rest")
	_step(1)
	check(_sweeps.dot_position != spot, "then moves on")


func test_pause_in_a_preview() -> void:
	await _open_and_start()
	_score()
	_step(10)
	check(_sweeps.is_previewing(), "previewing")
	check_eq(_get_text("Center/State"), "Next sweep", "HUD in a preview")
	await _check_pause_keeps_everything("preview")
	# The preview began at the end of the scoring tick.
	_step(SHIPPED.sweeps[1].preview_ticks - 10)
	check(_sweeps.is_previewing(), "previews for the rest")
	_step(1)
	check(_sweeps.is_dot_active(), "then the dot appears")


func test_pause_in_a_miss_recovery() -> void:
	await _open_and_start()
	_miss()
	# Past the lunge, then again within a fresh one.
	_step(SHIPPED.lunge_ticks + 3)
	await _check_pause_keeps_everything("recovery")
	check_eq(
		_pounce.recovery_ticks_left, SHIPPED.recovery_ticks - SHIPPED.lunge_ticks - 3,
		"recovery left"
	)
	check_eq(_get_text("Center/State"), "Recovering", "HUD in recovery")
	_step(_pounce.recovery_ticks_left)
	check(_pounce.can_pounce(), "recovers after the rest")
	_miss()
	_step(3)
	await _check_pause_keeps_everything("lunge")
	_step(SHIPPED.lunge_ticks - 3)
	check(not _ozzie.is_lunging(), "lunges for the rest")


func test_timeout_at_zero() -> void:
	for points: int in SHIPPED.points_to_win:
		await _open_and_start()
		for point: int in points:
			_score()
			_step(60)
		check_eq(_run.state, Run.State.PLAYING, "%d points do not end the run" % points)
		_run.ticks_left = 2
		_step(1)
		check_eq(_run.state, Run.State.PLAYING, "one tick before zero")
		check_eq(_get_text("Clock"), "1", "clock rounds up")
		_cues.clear()
		_step(1)
		check_eq(_run.ticks_left, 0, "clock")
		check_eq(_run.state, Run.State.TIMED_OUT, "timeout with %d points" % points)
		check_eq(_get_text("Clock"), "0", "clock text")
		_check_panel("ResultPanel", "RetryButton", false)
		_check_result("The dot got away", "Almosts %d/3  ·  0 s left" % points)
		check_eq(_cues, PackedStringArray(["result_timeout_huff"]), "cue")
		_check_frozen()
		check_eq(_pounce.score, points, "score is kept")
		_main.free()


func test_timeout_cuts_a_lunge_and_recovery_short() -> void:
	await _open_and_start()
	_miss()
	_run.ticks_left = 3
	_step(3)
	check_eq(_run.state, Run.State.TIMED_OUT, "state")
	check(not _ozzie.is_lunging(), "no lunge")
	check_eq(_pounce.recovery_ticks_left, 0, "no recovery")
	_check_frozen()
	_step(SHIPPED.feedback_ticks)
	check(not (_feedback.get_node("Label") as Label).visible, "the room label still ends")


func test_second_point_on_the_last_tick_times_out() -> void:
	await _open_and_start()
	_score()
	_step(60)
	_run.ticks_left = 1
	_score()
	check_eq(_run.state, Run.State.TIMED_OUT, "state")
	_check_result("The dot got away", "Almosts 2/3  ·  0 s left")
	_check_frozen()


func test_win_waits_for_the_halt_with_the_clock_frozen() -> void:
	await _open_and_start()
	_score_until_last()
	var before: int = _run.ticks_left
	_cues.clear()
	_score()
	check(_pounce.has_won(), "won")
	check_eq(_run.ticks_left, before - 1, "the scoring tick is the last to count")
	for tick: int in SHIPPED.lunge_ticks - 1:
		_step(1)
		check(not _ozzie.is_halted, "lunging on tick %d" % (tick + 1))
		check_eq(_run.state, Run.State.PLAYING, "no result on tick %d" % (tick + 1))
		check(not _panels.visible, "no panel on tick %d" % (tick + 1))
	_step(1)
	check(_ozzie.is_halted, "halted")
	check_eq(_run.state, Run.State.WON, "result with the halt")
	check_eq(_run.ticks_left, before - 1, "frozen clock")
	_check_panel("ResultPanel", "RetryButton", false)
	_check_result("Three almosts!", "Almosts 3/3  ·  %d s left" % ceili((before - 1) / 60.0))
	check_eq((_ozzie.get_node("Visual") as OzzieVisual).pose, OzzieVisual.Pose.WIN, "belly flop")
	check_eq(_cues, PackedStringArray(["pounce_thump", "result_win_bark"]), "one win cue")
	_check_frozen()


func test_third_point_on_the_last_tick_wins() -> void:
	await _open_and_start()
	_score_until_last()
	_run.ticks_left = 1
	_score()
	check_eq(_run.ticks_left, 0, "clock")
	check_eq(_run.state, Run.State.PLAYING, "no timeout")
	_step(SHIPPED.lunge_ticks)
	check_eq(_run.state, Run.State.WON, "state")
	_check_result("Three almosts!", "Almosts 3/3  ·  0 s left")


func test_pause_during_the_winning_lunge() -> void:
	await _open_and_start()
	_score_until_last()
	_score()
	_step(5)
	await _check_pause_keeps_everything("winning lunge")
	_step(SHIPPED.lunge_ticks - 6)
	check_eq(_run.state, Run.State.PLAYING, "one tick to go")
	_step(1)
	check_eq(_run.state, Run.State.WON, "wins after resuming")


func test_retry_restores_everything() -> void:
	await _open_and_start()
	var clean: Array = _get_snapshot()
	_step(1)
	var clean_after_tick: Array = _get_snapshot()
	for device: String in ["space", "gamepad", "mouse"]:
		for is_win: bool in [true, false]:
			var label: String = "%s after a %s" % [device, "win" if is_win else "timeout"]
			_score_until_last()
			if is_win:
				_score()
				_step(SHIPPED.lunge_ticks)
				check_eq(_run.state, Run.State.WON, "%s: won" % label)
			else:
				_miss()
				_run.ticks_left = 4
				_step(4)
				check_eq(_run.state, Run.State.TIMED_OUT, "%s: timed out" % label)
			_tap(KEY_ESCAPE)
			check(not get_tree().paused, "%s: results cannot pause" % label)
			_step(SHIPPED.retry_delay_ticks)
			_confirm(device)
			check_eq(_get_snapshot(), clean, "%s: state" % label)
			_step(1)
			check_eq(_get_snapshot(), clean_after_tick, "%s: after a tick" % label)
			check(not _panels.visible, "%s: panel closed" % label)


func test_retry_cuts_the_result_cue() -> void:
	for is_win: bool in [true, false]:
		await _open_and_start()
		_finish(is_win)
		var cue: AudioStreamPlayer = _audio.get_node("Win" if is_win else "Timeout")
		check(cue.playing, "%s plays on the result" % cue.name)
		_step(SHIPPED.retry_delay_ticks)
		check(cue.playing, "%s plays until Retry" % cue.name)
		_cues.clear()
		_confirm("space")
		check(not cue.playing, "%s stops on Retry" % cue.name)
		_step(1)
		check_eq(_cues, PackedStringArray(["pointer_click"]), "opening cue")
		_main.free()


func test_resuming_the_winning_lunge_keeps_the_win_cue() -> void:
	await _open_and_start()
	_score_until_last()
	_score()
	var cue: AudioStreamPlayer = _audio.get_node("Win")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	check_eq(_run.state, Run.State.PLAYING, "resumed")
	check(cue.playing, "still playing")


func test_disabled_buttons_have_a_dashed_border() -> void:
	await _open()
	var button: Button = _get_button("RetryButton")
	var style: DashedStyleBox = button.get_theme_stylebox(&"disabled") as DashedStyleBox
	check(style != null, "dashed style")
	if style == null:
		return
	check_eq(style.bg_color.to_html(false), "625477", "fill")
	check_eq(style.border_color.to_html(false), "e1cbd0", "border")
	check_eq(style.border_width, 1.0, "border width")
	check_eq(
		button.get_theme_color(&"font_disabled_color").to_html(false), "fff7eb", "label"
	)
	check_eq(
		style.get_minimum_size(), button.get_theme_stylebox(&"normal").get_minimum_size(),
		"same margins as an enabled button"
	)
	var rect: Rect2 = Rect2(10, 20, 120, 44)
	var dashes: Array[PackedVector2Array] = style.get_dashes(rect)
	check(dashes.size() > 20, "%d dashes" % dashes.size())
	for index: int in dashes.size():
		var dash: PackedVector2Array = dashes[index]
		var next: PackedVector2Array = dashes[(index + 1) % dashes.size()]
		check(dash[-1].distance_to(next[0]) > 3.0, "gap after dash %d" % index)
		for point: Vector2 in dash:
			check(rect.grow(-0.49).has_point(point), "dash %d is inside" % index)


func test_result_time_rounds_up_like_the_clock() -> void:
	# Ticks on the clock before the last point, which takes one more.
	var expected: Dictionary[int, int] = {1: 0, 2: 1, 61: 1, 62: 2, 1905: 32}
	for ticks: int in expected:
		await _open_and_start()
		_score_until_last()
		_run.ticks_left = ticks
		_score()
		_step(SHIPPED.lunge_ticks)
		_check_result("Three almosts!", "Almosts 3/3  ·  %d s left" % expected[ticks])
		check_eq(_get_text("Clock"), str(expected[ticks]), "HUD at %d ticks" % (ticks - 1))
		_main.free()


func test_retry_drops_presses_during_the_delay() -> void:
	check_eq(SHIPPED.retry_delay_ticks, 30, "delay")
	for is_win: bool in [true, false]:
		for device: String in ["space", "gamepad", "mouse"]:
			var label: String = "%s after a %s" % [device, "win" if is_win else "timeout"]
			await _open_and_start()
			_finish(is_win)
			var result: Run.State = _run.state
			# Lay out, so that the mouse really hits the button.
			await get_tree().process_frame
			for tick: int in SHIPPED.retry_delay_ticks:
				_confirm(device)
				check_eq(_run.state, result, "%s: dropped after %d ticks" % [label, tick])
				_check_panel("ResultPanel", "RetryButton", false)
				_step(1)
			_check_panel("ResultPanel", "RetryButton")
			_step(5)
			check_eq(_run.state, result, "%s: no press is queued" % label)
			_confirm(device)
			check_eq(_run.state, Run.State.PLAYING, "%s: a fresh press retries" % label)
			_step(1)
			check(not _ozzie.is_lunging(), "%s: no pounce" % label)
			_main.free()


func test_a_press_held_into_retry_needs_a_fresh_one() -> void:
	for is_win: bool in [true, false]:
		for device: String in ["space", "gamepad", "mouse"]:
			var label: String = "%s after a %s" % [device, "win" if is_win else "timeout"]
			await _open_and_start()
			_finish(is_win)
			var result: Run.State = _run.state
			await get_tree().process_frame
			_step(SHIPPED.retry_delay_ticks - 1)
			_send_confirm(device, true)
			_step(1)
			_check_panel("ResultPanel", "RetryButton")
			if device == "space":
				_send_key(KEY_SPACE, true, true)
			_step(5)
			_send_confirm(device, false)
			check_eq(_run.state, result, "%s: the held press is dropped" % label)
			_confirm(device)
			check_eq(_run.state, Run.State.PLAYING, "%s: a fresh press retries" % label)
			_main.free()


func test_win_panel_never_covers_the_belly_flop() -> void:
	var frame: Rect2 = Rect2(Vector2.ZERO, SHIPPED.logical_size)
	var bounds: Rect2 = SHIPPED.center_bounds()
	await _open_and_start()
	_finish(false)
	await get_tree().process_frame
	var centered: Rect2 = _get_result_rect()
	var offset: Vector2 = centered.get_center() - SHIPPED.floor_rect.get_center()
	check(offset.length() <= 1.0, "timeout is centered")
	_main.free()

	await _open_and_start()
	_finish(true)
	# Across the whole floor, facing every way. Glyphs change the panel's width.
	for x: float in [bounds.position.x, 330, 479, 480, 481, 630, bounds.end.x]:
		for y: float in [bounds.position.y, 200, 294, 390, bounds.end.y]:
			for step: int in 8:
				for device: SteeringInput.Device in [
					SteeringInput.Device.KEYBOARD, SteeringInput.Device.GAMEPAD,
				]:
					_place(Vector2(x, y))
					_ozzie.facing = Vector2.from_angle(TAU * step / 8)
					_panels._on_device_changed(device)
					var container: Container = _panels.get_node("Floor")
					container.notification(Container.NOTIFICATION_SORT_CHILDREN)
					container.sort_children.emit()
					var panel: Rect2 = _get_result_rect()
					var pose: Rect2 = _ozzie.get_pose_bounds()
					var label: String = "at %s facing %d" % [_ozzie.position, step * 45]
					check(not panel.intersects(pose), "%s: clear of Ozzie" % label)
					check(frame.encloses(panel), "%s: panel on screen" % label)
					check(frame.encloses(pose), "%s: pose on screen" % label)
					check_eq(panel.size.y, centered.size.y, "%s: normal height" % label)
	_main.free()


## Real wins, laid out by the engine itself.
func test_win_panel_moves_to_the_roomier_side() -> void:
	var middle: float = SHIPPED.floor_rect.get_center().x
	for x: float in [100.0, 400.0, 560.0, 860.0]:
		await _open_and_start()
		_score_until_last()
		_score()
		_step(SHIPPED.lunge_ticks - 1)
		_place(Vector2(x, 294))
		_step(1)
		for frame: int in 2:
			await get_tree().process_frame
		var panel: Rect2 = _get_result_rect()
		var label: String = "win at x %d, panel %s" % [x, panel]
		check_eq(_run.state, Run.State.WON, label)
		check(not panel.intersects(_ozzie.get_pose_bounds()), "%s: clear of Ozzie" % label)
		match x:
			400.0:
				check(panel.position.x > x, "%s: moved right" % label)
			560.0:
				check(panel.end.x < x, "%s: moved left" % label)
			_:
				check(absf(panel.get_center().x - middle) <= 1.0, "%s: stays centered" % label)
		_main.free()


func test_debug_key_only_works_in_play() -> void:
	await _open()
	_tap(Main.DEBUG_NEXT_SWEEP_KEY)
	check(not _sweeps.is_previewing(), "title")
	_confirm("space")
	_step(1)
	_tap(KEY_ESCAPE)
	_tap(Main.DEBUG_NEXT_SWEEP_KEY)
	check_eq(_sweeps.sweep_index, 0, "paused")
	_tap(KEY_ESCAPE)
	_tap(Main.DEBUG_NEXT_SWEEP_KEY)
	check_eq(_sweeps.sweep_index, 1, "playing")
	_run.ticks_left = 1
	_step(1)
	_tap(Main.DEBUG_NEXT_SWEEP_KEY)
	check_eq(_sweeps.sweep_index, 1, "timed out")
	check(not _sweeps.is_previewing(), "stays stopped")
	_step(SHIPPED.retry_delay_ticks)
	_confirm("space")
	_score_until_last()
	_score()
	_step(SHIPPED.lunge_ticks)
	_tap(Main.DEBUG_NEXT_SWEEP_KEY)
	check(not _sweeps.is_previewing(), "won")


func test_panels_keep_clicks_from_the_floor() -> void:
	await _open()
	var steering: SteeringInput = _ozzie.get_node("SteeringInput")
	_click(Vector2(100, 480), true)
	check(not steering.is_pointer_armed(), "press beside the title")
	_click(Vector2(100, 480), false)
	_confirm("space")
	_click(Vector2(100, 480), true)
	check(steering.is_pointer_armed(), "press in play")
	_tap(KEY_ESCAPE)
	check(not steering.is_pointer_armed(), "pause discards it")
	_tap(KEY_ESCAPE)
	check(not steering.is_pointer_armed(), "resuming needs a fresh press")
	_click(Vector2(100, 480), false)
	_click(Vector2(100, 480), true)
	_run.ticks_left = 1
	_step(1)
	check(not steering.is_pointer_armed(), "a result discards it")
	_click(Vector2(100, 480), false)
	_step(SHIPPED.retry_delay_ticks)
	_click(Vector2(100, 480), true)
	_click(Vector2(100, 480), false)
	check(_get_button("RetryButton").has_focus(), "the button keeps focus after clicks")


func test_hud_follows_the_pounce_state() -> void:
	await _open_and_start()
	var fill: ColorRect = _hud.get_node("Recovery")
	var glyph: InputGlyph = _hud.get_node("Center/Glyph")
	_step(1)
	check_eq(_get_text("Score"), "Almosts 0/3", "score")
	check_eq(_get_text("Center/State"), "Get close, then pounce", "out of range")
	check(glyph.visible, "hint has a glyph")
	check(not fill.visible, "no fill")
	_place(_sweeps.dot_position)
	_step(1)
	check_eq(_get_text("Center/State"), "Pounce!", "ready")
	check(not glyph.visible, "no glyph when ready")
	_miss()
	check_eq(_get_text("Center/State"), "Recovering", "after a miss")
	check(fill.visible, "fill after a miss")
	var width: float = fill.size.x
	_step(SHIPPED.recovery_ticks - 1)
	check(fill.size.x > width, "the fill grows")
	_step(1)
	check(not fill.visible, "no fill once recovered")
	_score()
	check_eq(_get_text("Score"), "Almosts 1/3", "score after a point")
	check_eq(_get_text("Center/State"), "Next sweep", "preview")


func test_clock_digits_share_one_width() -> void:
	await _open()
	var clock: Label = _hud.get_node("Clock")
	var font: Font = clock.get_theme_font(&"font")
	var font_size: int = clock.get_theme_font_size(&"font_size")
	var width: float = font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	for digit: int in 10:
		var digit_size: Vector2 = font.get_string_size(
			str(digit), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		check_eq(digit_size.x, width, "width of %d" % digit)


func test_glyphs_follow_the_last_device() -> void:
	await _open_and_start()
	var start: Vector2 = Vector2(400, 440)
	_check_device(SteeringInput.Device.KEYBOARD, "default")
	_send_pad(JOY_BUTTON_X, true)
	_check_device(SteeringInput.Device.GAMEPAD, "gamepad button")
	_tap(KEY_W)
	_check_device(SteeringInput.Device.KEYBOARD, "mapped key")
	_send_pad(JOY_BUTTON_X, false)
	_check_device(SteeringInput.Device.KEYBOARD, "a release does not switch")
	_send_pad(JOY_BUTTON_Y, true)
	_send_pad(JOY_BUTTON_Y, false)
	_check_device(SteeringInput.Device.KEYBOARD, "unmapped button")
	_click(start, true)
	_check_device(SteeringInput.Device.MOUSE, "mouse button")
	_tap(KEY_P)
	_check_device(SteeringInput.Device.MOUSE, "unmapped key")
	_tap(KEY_SPACE)
	_check_device(SteeringInput.Device.KEYBOARD, "Space")
	_move_pointer(start + Vector2(2.5, 0))
	_check_device(SteeringInput.Device.KEYBOARD, "small pointer motion")
	_move_pointer(start + Vector2(6, 0))
	_check_device(SteeringInput.Device.MOUSE, "deliberate pointer motion")
	_tap(KEY_SPACE)
	_move_pointer(start + Vector2(16, 0))
	_check_device(SteeringInput.Device.MOUSE, "a tie goes to the steering device")
	_click(start, false)
	_move_pointer(start + Vector2(60, 0))
	_tap(KEY_SPACE)
	_check_device(SteeringInput.Device.KEYBOARD, "motion without a press")
	_send_stick(0.19)
	_check_device(SteeringInput.Device.KEYBOARD, "stick in the dead zone")
	_send_stick(0.25)
	_check_device(SteeringInput.Device.GAMEPAD, "stick entering the active range")
	_tap(KEY_SPACE)
	_check_device(SteeringInput.Device.KEYBOARD, "a held stick does not switch")
	_send_stick(0.33)
	_check_device(SteeringInput.Device.KEYBOARD, "small stick change")
	_send_stick(0.45)
	_check_device(SteeringInput.Device.GAMEPAD, "deliberate stick change")
	_tap(KEY_SPACE)
	_tap_pad(JOY_BUTTON_X)
	_check_device(SteeringInput.Device.GAMEPAD, "the latest press in a tick wins")
	_tap_pad(JOY_BUTTON_X)
	_tap(KEY_SPACE)
	_check_device(SteeringInput.Device.KEYBOARD, "in either order")


## The held D key steers, but was pressed on an earlier tick, so it is not tied.
func test_glyph_ties_without_the_steering_device_use_the_fallback_order() -> void:
	await _open_and_start()
	var start: Vector2 = Vector2(400, 440)
	_click(start, true)
	_hold(KEY_D)
	_check_device(SteeringInput.Device.KEYBOARD, "D steers")
	var steering: SteeringInput = _ozzie.get_node("SteeringInput")
	check_eq(steering.get_driving_device(), SteeringInput.Device.KEYBOARD, "driving device")
	_move_pointer(start + Vector2(20, 0))
	_check_device(SteeringInput.Device.MOUSE, "pointer motion alone")
	_send_stick(0.5)
	_move_pointer(start + Vector2(40, 0))
	_check_device(SteeringInput.Device.GAMEPAD, "gamepad before mouse")
	_send_key(KEY_D, false)
	_check_device(SteeringInput.Device.GAMEPAD, "a release does not switch")
	_send_stick(0.0)
	_check_device(SteeringInput.Device.GAMEPAD, "a centered stick does not switch")
	_send_pad(JOY_BUTTON_DPAD_LEFT, true)
	_check_device(SteeringInput.Device.GAMEPAD, "D-pad steers")
	_tap(KEY_SPACE)
	_move_pointer(start + Vector2(60, 0))
	check_eq(steering.get_driving_device(), SteeringInput.Device.GAMEPAD, "D-pad drives")
	_check_device(SteeringInput.Device.KEYBOARD, "keyboard before mouse")
	_send_pad(JOY_BUTTON_DPAD_LEFT, false)


func test_glyphs_switch_on_panels_too() -> void:
	await _open()
	_tap_pad(JOY_BUTTON_DPAD_LEFT)
	_step(1)
	check(_panels.glyphs.size() == 6, "all glyphs are listed")
	for glyph: InputGlyph in _panels.glyphs:
		check_eq(glyph.device, SteeringInput.Device.GAMEPAD, "%s" % glyph.get_path())
		check(glyph.get_minimum_size().x > 0.0, "%s draws something" % glyph.get_path())
	_confirm("space")
	check(not get_tree().paused, "playing")
	_step(1)
	_tap(KEY_ESCAPE)
	check(get_tree().paused, "paused")
	check_eq(_input_tracker.device, SteeringInput.Device.KEYBOARD, "device before")
	check_eq(_panels.glyphs[4].device, SteeringInput.Device.KEYBOARD, "pause panel before")
	# Not stepped by hand: the tracker has to run in a paused tree.
	_input_tracker.set_physics_process(true)
	_tap_pad(JOY_BUTTON_DPAD_LEFT)
	for tick: int in 3:
		await get_tree().physics_frame
	check_eq(_input_tracker.device, SteeringInput.Device.GAMEPAD, "device while paused")
	check_eq(_panels.glyphs[4].device, SteeringInput.Device.GAMEPAD, "pause panel")


func test_real_loop_runs_the_clock_after_the_pounce() -> void:
	await _open()
	check(_pounce.get_index() < _run.get_index(), "the clock comes after the pounce")
	check(_run.get_index() < _audio.get_index(), "the audio comes last")
	for node: Node in _get_ticked():
		check_eq(node.process_physics_priority, 0, "priority of %s" % node.name)
		node.set_physics_process(true)
	_confirm("space")
	for tick: int in 10:
		await get_tree().physics_frame
	var left: int = _run.ticks_left
	check(left < SHIPPED.run_ticks and left >= SHIPPED.run_ticks - 11, "clock at %d" % left)
	_tap(KEY_ESCAPE)
	var before: Array = _get_snapshot()
	for tick: int in 10:
		await get_tree().physics_frame
	check_eq(_get_snapshot(), before, "nothing moves while paused")


func _open() -> void:
	_main = MAIN_SCENE.instantiate()
	add_child(_main)
	_run = _main.get_node("Run")
	_ozzie = _main.get_node("Ozzie")
	_sweeps = _main.get_node("Sweeps")
	_pounce = _main.get_node("Pounce")
	_feedback = _main.get_node("PounceFeedback")
	_input_tracker = _main.get_node("ActiveInput")
	_hud = _main.get_node("UI/Hud")
	_panels = _main.get_node("UI/Panels")
	_audio = _main._audio_cues
	_cues.clear()
	_audio.cue_played.connect(
		func(stream: AudioStream) -> void:
			_cues.append(stream.resource_path.get_file().get_basename())
	)
	for node: Node in _get_ticked():
		node.set_physics_process(false)
	# Let the physics server register the bodies and the containers lay out.
	for tick: int in 3:
		await get_tree().physics_frame
	await get_tree().process_frame


func _open_and_start() -> void:
	await _open()
	_run.start_run()


func _get_ticked() -> Array[Node]:
	return [_ozzie, _sweeps, _feedback, _pounce, _run, _input_tracker, _audio]


func _step(ticks: int) -> void:
	for tick: int in ticks:
		for node: Node in _get_ticked():
			node._physics_process(TICK)
	_hud.refresh()


func _step_until(condition: Callable) -> void:
	for tick: int in 600:
		if condition.call():
			return
		_step(1)
	check(false, "the condition is met in time")


func _place(where: Vector2) -> void:
	_ozzie.position = where
	_ozzie.velocity = Vector2.ZERO


## Puts Ozzie on the dot and pounces. Waits for a dot first.
func _score() -> void:
	_step_until(_pounce.can_pounce)
	_place(_sweeps.dot_position)
	var before: int = _pounce.score
	_tap(KEY_SPACE)
	_step(1)
	check_eq(_pounce.score, before + 1, "scored")


func _score_until_last() -> void:
	while _pounce.score < SHIPPED.points_to_win - 1:
		_score()
	_step_until(_pounce.can_pounce)


func _finish(is_win: bool) -> void:
	if is_win:
		_score_until_last()
		_score()
		_step(SHIPPED.lunge_ticks)
	else:
		_run.ticks_left = 1
		_step(1)
	check_eq(_run.state, Run.State.WON if is_win else Run.State.TIMED_OUT, "finished")


func _get_result_rect() -> Rect2:
	var panel: Control = _panels.get_node("%ResultPanel")
	var container: Control = _panels.get_node("Floor")
	return Rect2(container.position + panel.position, panel.size)


func _miss() -> void:
	_step_until(_pounce.can_pounce)
	var is_left: bool = _sweeps.dot_position.x < SHIPPED.logical_size.x / 2.0
	_place(Vector2(800 if is_left else 150, 300))
	_tap(KEY_SPACE)
	_step(1)
	check_eq(_pounce.recovery_ticks_left, SHIPPED.recovery_ticks, "missed")


## Everything that a pause must keep and a retry must reset.
func _get_snapshot() -> Array:
	var visual: OzzieVisual = _ozzie.get_node("Visual")
	var ring: RangeRing = _main.get_node("RangeRing")
	var label: Label = _feedback.get_node("Label")
	return [
		_run.ticks_left, _ozzie.position, _ozzie.velocity, _ozzie.facing, _ozzie.is_halted,
		_ozzie._lunge_ticks_left, visual.pose, _pounce.score, _pounce.recovery_ticks_left,
		_sweeps.sweep_index, _sweeps._state, _sweeps._preview_ticks_left,
		_sweeps._dwell_ticks_left, _sweeps._origin_index, _sweeps._travelled,
		_sweeps.dot_position, (_sweeps.get_node("Dot") as Node2D).visible,
		(_sweeps.get_node("Diamond") as Node2D).visible,
		(_sweeps.get_node("Chevron") as Node2D).visible, ring.visible, ring.is_ready,
		ring.position, label.visible, _feedback._label_ticks_left, _feedback._ripple_ticks_left,
	]


## Pauses, lets the real loop run, resumes, and compares. Leaves the hand
## stepping in charge.
func _check_pause_keeps_everything(label: String) -> void:
	var before: Array = _get_snapshot()
	_tap(KEY_ESCAPE)
	check_eq(_run.state, Run.State.PAUSED, "%s: paused" % label)
	for node: Node in _get_ticked():
		node.set_physics_process(true)
	for tick: int in 10:
		await get_tree().physics_frame
	await get_tree().process_frame
	check_eq(_get_snapshot(), before, "%s: while paused" % label)
	for node: Node in _get_ticked():
		node.set_physics_process(false)
	_tap(KEY_ESCAPE)
	check_eq(_run.state, Run.State.PLAYING, "%s: resumed" % label)
	check_eq(_get_snapshot(), before, "%s: after resuming" % label)


func _check_frozen() -> void:
	var from: Vector2 = _ozzie.position
	var clock: int = _run.ticks_left
	var points: int = _pounce.score
	_hold(KEY_D)
	for tick: int in 30:
		_step(1)
	_send_key(KEY_D, false)
	check_eq(_ozzie.position, from, "Ozzie stays put")
	check_eq(_run.ticks_left, clock, "the clock stays")
	check_eq(_pounce.score, points, "the score stays")
	check(not _sweeps.is_dot_active() and not _sweeps.is_previewing(), "no dot")
	check(not (_main.get_node("RangeRing") as Node2D).visible, "no ring")


func _check_panel(panel_name: String, button_name: String, is_enabled: bool = true) -> void:
	check(_panels.visible, "%s: panels are open" % panel_name)
	for other: String in ["StartPanel", "PausePanel", "ResultPanel"]:
		var panel: Control = _panels.get_node("%" + other)
		check_eq(panel.visible, other == panel_name, "%s visible" % other)
	check_eq(_get_button(button_name).disabled, not is_enabled, "%s disabled" % button_name)
	check_eq(_get_button(button_name).has_focus(), is_enabled, "%s has focus" % button_name)


func _check_result(heading: String, summary: String) -> void:
	check_eq((_panels.get_node("%ResultHeading") as Label).text, heading, "heading")
	check_eq((_panels.get_node("%ResultSummary") as Label).text, summary, "summary")


func _check_device(expected: SteeringInput.Device, label: String) -> void:
	_input_tracker._physics_process(TICK)
	_hud.refresh()
	check_eq(_input_tracker.device, expected, label)
	var glyph: InputGlyph = _hud.get_node("Center/Glyph")
	check_eq(glyph.device, expected, "%s: HUD glyph" % label)


func _get_text(path: String) -> String:
	return (_hud.get_node(path) as Label).text


func _get_button(button_name: String) -> Button:
	return _panels.get_node("%" + button_name)


## Presses and releases the open panel's button with one kind of device.
func _confirm(device: String) -> void:
	_send_confirm(device, true)
	_send_confirm(device, false)


func _send_confirm(device: String, pressed: bool) -> void:
	match device:
		"space":
			_send_key(KEY_SPACE, pressed)
		"gamepad":
			_send_pad(JOY_BUTTON_A, pressed)
		"mouse":
			for button_name: String in ["StartButton", "ResumeButton", "RetryButton"]:
				var button: Button = _get_button(button_name)
				if button.is_visible_in_tree():
					_click(button.get_global_rect().get_center(), pressed)
					return
			check(false, "a button is open")


## Clicks a spot in logical pixels.
func _click(where: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = get_viewport().canvas_transform * where
	event.global_position = event.position
	get_viewport().push_input(event, true)


func _move_pointer(where: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = get_viewport().canvas_transform * where
	event.global_position = event.position
	get_viewport().push_input(event, true)


func _tap(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


func _hold(key: Key) -> void:
	_send_key(key, true)


func _send_key(key: Key, pressed: bool, is_echo: bool = false) -> void:
	if pressed and not _held_keys.has(key):
		_held_keys.append(key)
	elif not pressed:
		_held_keys.erase(key)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.echo = is_echo
	_send(event)


func _tap_pad(button: JoyButton) -> void:
	_send_pad(button, true)
	_send_pad(button, false)


func _send_pad(button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	_send(event)


func _send_stick(x: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = x
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
