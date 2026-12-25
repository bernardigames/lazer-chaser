extends "res://tests/base_test.gd"
## Triggers of the sound cues. Uses the gameplay scenes without the main scene,
## and steps ticks by hand in tree order.

const AudioCues: GDScript = preload("res://scripts/audio_cues.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const RangeRing: GDScript = preload("res://scripts/range_ring.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const CUES_SCENE: PackedScene = preload("res://scenes/audio_cues.tscn")
const OZZIE_SCENE: PackedScene = preload("res://scenes/ozzie.tscn")
const SWEEPS_SCENE: PackedScene = preload("res://scenes/sweeps.tscn")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")
const TICK: float = 1.0 / 60.0

var _ozzie: Ozzie
var _sweeps: SweepRunner
var _pounce: Pounce
var _cues: AudioCues
var _log: PackedStringArray = []


func _exit_tree() -> void:
	get_tree().paused = false
	Input.action_release(&"action_secondary")


func test_every_sweep_clicks_when_its_dot_spawns() -> void:
	_start()
	check_eq(_log, PackedStringArray(), "before the first tick")
	_step_sweeps(1)
	check_eq(_log, PackedStringArray(["pointer_click"]), "opening")
	_log.clear()
	_sweeps.advance_sweep()
	_step_sweeps(SHIPPED.sweeps[1].preview_ticks)
	check_eq(_log, PackedStringArray(), "silent preview")
	_step_sweeps(1)
	check_eq(_log, PackedStringArray(["pointer_click"]), "second sweep")


func test_miss_plays_only_the_light_thump() -> void:
	_start()
	_step_sweeps(1)
	_log.clear()
	_press_pounce(_sweeps.dot_position + Vector2(-400, 0))
	check_eq(_log, PackedStringArray(["pounce_thump_miss"]), "cues")


func test_hits_thump_and_huff_until_the_last_point() -> void:
	_start()
	_pounce.won.connect(_cues.play_win)
	for point: int in range(1, SHIPPED.points_to_win + 1):
		_step_sweeps(SHIPPED.sweeps[_sweeps.sweep_index].preview_ticks + 1)
		_log.clear()
		_ozzie.start_lunge(0.0, 0)
		_press_pounce(_sweeps.dot_position)
		var is_last: bool = point == SHIPPED.points_to_win
		check_eq(
			_log,
			PackedStringArray(["pounce_thump", "result_win_bark" if is_last else "ozzie_huff"]),
			"point %d" % point
		)


func test_claw_taps_start_at_the_threshold_and_fade_out() -> void:
	_start()
	var player: AudioStreamPlayer = _cues.get_node("ClawTaps")
	check_eq((player.stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD, "loops")
	_step_at(SHIPPED.claw_loop_min_speed - 0.1)
	check(not player.playing, "silent below the threshold")
	_step_at(SHIPPED.claw_loop_min_speed)
	_step_at(SHIPPED.run_speed)
	check(player.playing, "plays from the threshold")
	check_eq(_log, PackedStringArray(["claw_taps_loop"]), "started once")
	var fade_ticks: int = roundi(AudioCues.CLAW_FADE_TIME / TICK)
	for tick: int in fade_ticks - 1:
		_step_at(SHIPPED.claw_loop_min_speed - 0.1)
	check(player.playing and player.volume_linear < 0.5, "still fading")
	_step_at(SHIPPED.claw_loop_min_speed)
	check_eq(player.volume_linear, 1.0, "speeding up cancels the fade")
	for tick: int in fade_ticks:
		_step_at(0.0)
	check(not player.playing, "stopped after the fade")


func test_scuff_needs_a_fresh_brake_press_above_the_threshold() -> void:
	_start()
	check_eq(_brake_from(SHIPPED.brake_scuff_min_speed), 0, "at the threshold")
	check_eq(_brake_from(SHIPPED.brake_scuff_min_speed + 0.1), 1, "above it, held for two ticks")
	_step_at(SHIPPED.run_speed)
	_ozzie.start_lunge(SHIPPED.run_speed, 5)
	_step_at(SHIPPED.run_speed)
	_log.clear()
	Input.action_press(&"action_secondary")
	_step_at(SHIPPED.run_speed)
	check_eq(_log.count("paw_scuff"), 0, "Brake is locked during a lunge")


func test_results_stop_the_claw_taps_until_the_next_run() -> void:
	_start()
	var player: AudioStreamPlayer = _cues.get_node("ClawTaps")
	for result: String in ["result_win_bark", "result_timeout_huff"]:
		_step_at(SHIPPED.run_speed)
		check(player.playing, "running")
		_log.clear()
		if result == "result_win_bark":
			_cues.play_win()
		else:
			_cues.play_timeout()
		_step_at(SHIPPED.run_speed)
		check_eq(_log, PackedStringArray([result]), "result cue")
		check(not player.playing, "taps stay off after %s" % result)
		_sweeps.restart()
		_step_sweeps(1)


func test_stop_results_cuts_only_the_result_cues() -> void:
	_start()
	_step_sweeps(1)
	_cues.play_win()
	_cues.play_timeout()
	_cues.stop_results()
	for player: AudioStreamPlayer in _cues.find_children("*", "AudioStreamPlayer"):
		check_eq(player.playing, player.name == &"Click", "%s playing" % player.name)


func test_muting_silences_everything() -> void:
	_start()
	_step_at(SHIPPED.run_speed)
	_cues.play_win()
	_sweeps.restart()
	_step_sweeps(1)
	_step_at(SHIPPED.run_speed)
	_log.clear()
	_cues.muted = true
	_check_silent("on muting")
	_sweeps.restart()
	_step_sweeps(1)
	_press_pounce(_sweeps.dot_position)
	_step_at(SHIPPED.run_speed)
	_cues.play_timeout()
	_check_silent("while muted")
	check_eq(_log, PackedStringArray(), "cues while muted")
	_sweeps.restart()
	_step_sweeps(1)
	_cues.muted = false
	_step_at(SHIPPED.run_speed)
	check_eq(_log, PackedStringArray(["claw_taps_loop"]), "only the loop resumes")


func test_only_result_cues_play_while_paused() -> void:
	_start()
	get_tree().paused = true
	for player: AudioStreamPlayer in _cues.find_children("*", "AudioStreamPlayer"):
		var is_result: bool = player.name in [&"Win", &"Timeout"]
		check_eq(player.can_process(), is_result, player.name)


func _start() -> void:
	_ozzie = OZZIE_SCENE.instantiate()
	_sweeps = SWEEPS_SCENE.instantiate()
	var ring: RangeRing = RangeRing.new()
	ring.tuning = SHIPPED
	_pounce = Pounce.new()
	_pounce.tuning = SHIPPED
	_pounce.ozzie = _ozzie
	_pounce.sweeps = _sweeps
	_pounce.range_ring = ring
	_cues = CUES_SCENE.instantiate()
	for node: Node in [ring, _ozzie, _sweeps, _pounce, _cues]:
		add_child(node)
		node.set_physics_process(false)
	_cues.setup(_ozzie, _pounce, _sweeps, SHIPPED)
	_cues.cue_played.connect(
		func(stream: AudioStream) -> void:
			_log.append(stream.resource_path.get_file().get_basename())
	)


func _step_sweeps(ticks: int) -> void:
	for tick: int in ticks:
		_sweeps._physics_process(TICK)


## One tick of the cues, with Ozzie moving at `speed`.
func _step_at(speed: float) -> void:
	_ozzie.velocity = Vector2(speed, 0)
	_cues._physics_process(TICK)


func _press_pounce(from: Vector2) -> void:
	_ozzie.position = from
	var event: InputEventAction = InputEventAction.new()
	event.action = &"action_primary"
	event.pressed = true
	_pounce._unhandled_input(event)
	_pounce._physics_process(TICK)


## Returns how many scuffs a Brake press at `speed` plays.
func _brake_from(speed: float) -> int:
	_step_at(speed)
	_log.clear()
	Input.action_press(&"action_secondary")
	# Ozzie has already slowed down by the time the cues see the press.
	_step_at(speed - 10.0)
	_step_at(speed)
	Input.action_release(&"action_secondary")
	_step_at(0.0)
	return _log.count("paw_scuff")


func _check_silent(label: String) -> void:
	for player: AudioStreamPlayer in _cues.find_children("*", "AudioStreamPlayer"):
		check(not player.playing, "%s silent %s" % [player.name, label])
