extends "res://tests/base_test.gd"
## Checks the shipped tuning against docs/design/GDD.md. These tests fail on
## purpose when routes or speeds are re-tuned without updating the document.

const Main: GDScript = preload("res://scripts/main.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const Pounce: GDScript = preload("res://scripts/pounce.gd")
const Sweep: GDScript = preload("res://scripts/sweep.gd")
const SweepRunner: GDScript = preload("res://scripts/sweep_runner.gd")
const Tuning: GDScript = preload("res://scripts/tuning.gd")
const Run: GDScript = preload("res://scripts/run.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const SHIPPED: Tuning = preload("res://scripts/chase_tuning.tres")
const GDD_PATH: String = "res://docs/design/GDD.md"
const TICK: float = 1.0 / 60.0

## §2 cutoff run: where the pointer is held during each sweep, in order.
const CUTOFF_AIMS: Array[Array] = [
	[Vector2(421, 266), Vector2(580, 260), Vector2(840, 485)],
	[Vector2(569, 256), Vector2(265, 190), Vector2(770, 270)],
	[Vector2(645, 415), Vector2(865, 100)],
]
## §2 ticks on which Brake is first held, and on which each point scores.
const CUTOFF_BRAKE_TICKS: Array[int] = [244, 590, 786]
const CUTOFF_SCORE_TICKS: Array[int] = [251, 614, 796]
## §2 positions of Ozzie on those ticks, rounded.
const CUTOFF_POSITIONS: Array[Vector2] = [Vector2(810, 460), Vector2(752, 267), Vector2(846, 127)]
## §3 policy: when to aim for the next spot, when to brake, when to tap.
const AIM_REACHED_DISTANCE: float = 12.0
const BRAKE_DISTANCE: float = 58.0
const READY_TICKS_BEFORE_TAP: int = 6
## §2 time left when the timer freezes on the win.
const CUTOFF_SECONDS_LEFT: float = 31.73
const RUN_SECONDS: float = 45.0


func _exit_tree() -> void:
	_send_key(KEY_SHIFT, false)


func test_shipped_routes_match_the_gdd_tables() -> void:
	var sections: PackedStringArray = _read_sweep_sections()
	check_eq(sections.size(), SHIPPED.sweeps.size(), "number of sweeps")
	if sections.size() != SHIPPED.sweeps.size():
		return
	for index: int in sections.size():
		var sweep: Sweep = SHIPPED.sweeps[index]
		var label: String = "sweep %d" % (index + 1)
		var waypoints: PackedVector2Array = []
		var dwells: PackedInt32Array = []
		for row: RegExMatch in _find(r"(?m)^\| \((\d+), (\d+)\)[^|]*\| *(\d+) *\|", sections[index]):
			waypoints.append(Vector2(row.get_string(1).to_int(), row.get_string(2).to_int()))
			dwells.append(row.get_string(3).to_int())
		check(waypoints.size() >= 2, "%s has a table" % label)
		check_eq(sweep.waypoints, waypoints, "%s waypoints" % label)
		check_eq(sweep.dwell_ticks, dwells, "%s dwells" % label)
		check(sweep.segment_speeds.is_empty(), "%s has no segment speeds" % label)
		var speed: Array[RegExMatch] = _find(r"Travel speed \*\*(\d+) px/s\*\*", sections[index])
		var preview: Array[RegExMatch] = _find(r"Preview \*\*(\d+) ticks\*\*", sections[index])
		check(speed.size() == 1 and preview.size() == 1, "%s states speed and preview" % label)
		if speed.size() == 1 and preview.size() == 1:
			check_eq(sweep.speed, speed[0].get_string(1).to_float(), "%s speed" % label)
			check_eq(sweep.preview_ticks, preview[0].get_string(1).to_int(), "%s preview" % label)


## Plays the cutoff run in the real main scene, with a held pointer and keys.
func test_cutoff_walkthrough_scores_on_the_gdd_ticks() -> void:
	var main: Main = MAIN_SCENE.instantiate()
	add_child(main)
	var ozzie: Ozzie = main.get_node("Ozzie")
	var sweeps: SweepRunner = main.get_node("Sweeps")
	var pounce: Pounce = main.get_node("Pounce")
	var feedback: Node = main.get_node("PounceFeedback")
	var run: Run = main.get_node("Run")
	for node: Node in [ozzie, sweeps, feedback, pounce, run]:
		node.set_physics_process(false)
	run.start_run()
	await get_tree().physics_frame
	await get_tree().physics_frame

	var brake_ticks: Array[int] = []
	var score_ticks: Array[int] = []
	var positions: Array[Vector2] = []
	var aim_index: int = 0
	var ready_ticks: int = 0
	var is_braking: bool = false
	_hold_pointer(CUTOFF_AIMS[0][0])
	for tick: int in range(1, SHIPPED.run_ticks + 1):
		var aims: Array = CUTOFF_AIMS[pounce.score]
		var aim: Vector2 = aims[aim_index]
		if aim_index < aims.size() - 1 and ozzie.position.distance_to(aim) <= AIM_REACHED_DISTANCE:
			aim_index += 1
			aim = aims[aim_index]
		_hold_pointer(aim)
		var should_brake: bool = (
			aim_index == aims.size() - 1 and ozzie.position.distance_to(aim) <= BRAKE_DISTANCE
		)
		if should_brake != is_braking:
			is_braking = should_brake
			_send_key(KEY_SHIFT, is_braking)
			if is_braking and brake_ticks.size() == pounce.score:
				brake_ticks.append(tick)

		ozzie._physics_process(TICK)
		sweeps._physics_process(TICK)
		feedback._physics_process(TICK)
		ready_ticks = ready_ticks + 1 if pounce.can_score() else 0
		if ready_ticks == READY_TICKS_BEFORE_TAP:
			_send_key(KEY_SPACE, true)
			_send_key(KEY_SPACE, false)
		var score_before: int = pounce.score
		pounce._physics_process(TICK)
		run._physics_process(TICK)
		if pounce.score > score_before:
			score_ticks.append(tick)
			positions.append(ozzie.position.round())
			aim_index = 0
			ready_ticks = 0
		if pounce.has_won():
			break
	check_eq(score_ticks, CUTOFF_SCORE_TICKS, "score ticks")
	check_eq(brake_ticks, CUTOFF_BRAKE_TICKS, "brake ticks")
	check_eq(positions, CUTOFF_POSITIONS, "Ozzie's positions")
	check_eq(snappedf(run.get_seconds_left(), 0.01), CUTOFF_SECONDS_LEFT, "time left")


func test_run_length_matches_the_gdd() -> void:
	check_eq(SHIPPED.run_ticks * TICK, RUN_SECONDS, "run length in seconds")


## Text below each "#### Sweep n" heading, up to the next heading.
func _read_sweep_sections() -> PackedStringArray:
	var text: String = FileAccess.get_file_as_string(GDD_PATH)
	check(not text.is_empty(), "%s can be read" % GDD_PATH)
	var sections: PackedStringArray = []
	for section: RegExMatch in _find(r"(?m)^#### Sweep \d+\s*$([\s\S]*?)(?=^#|\z)", text):
		sections.append(section.get_string(1))
	return sections


func _find(pattern: String, text: String) -> Array[RegExMatch]:
	return RegEx.create_from_string(pattern).search_all(text)


## Presses, or drags the held press to, a spot in logical pixels.
func _hold_pointer(where: Vector2) -> void:
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = get_viewport().canvas_transform * where
	get_viewport().push_input(press, true)


func _send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
