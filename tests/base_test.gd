extends Node
## Base class for test suites: `extends "res://tests/base_test.gd"`.
##
## The runner creates a fresh instance for every test method, adds it to the
## scene tree, and frees it afterwards. Children added with add_child() are
## therefore cleaned up automatically.

const MainScene: PackedScene = preload("res://scenes/main.tscn")
const Main: GDScript = preload("res://scripts/main.gd")
const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")

var check_count: int = 0
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	check_count += 1
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	# Compare types first: == between some unrelated types is a script error.
	var is_equal: bool = typeof(actual) == typeof(expected) and actual == expected
	check(is_equal, "%s: expected %s, got %s" % [message, var_to_str(expected), var_to_str(actual)])


func check_near(actual: float, expected: float, slack: float, message: String) -> void:
	check(
		absf(actual - expected) <= slack,
		"%s: expected %.3f +-%.3f, got %.3f" % [message, expected, slack, actual]
	)


## Boots the real game with a throwaway save file and scripted input.
func boot_game(with_files: bool = true) -> Main:
	var main: Main = MainScene.instantiate()
	main.save_data.path = "user://test_%d.cfg" % OS.get_process_id()
	if FileAccess.file_exists(main.save_data.path):
		DirAccess.remove_absolute(main.save_data.path)
	main.assets.ignore_files = not with_files
	main.read_input = false
	add_child(main)
	seed_chase(main, 11)
	return main


## Makes the laser's choices repeatable. Call before the run starts.
func seed_chase(main: Main, value: int) -> void:
	main.director.random.seed = value
	main.director.reset()


func _exit_tree() -> void:
	var path: String = "user://test_%d.cfg" % OS.get_process_id()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Boots into free play: controls on, no clock, Ozzie standing at `at`.
func boot_sandbox(at: Vector3, facing: Vector3 = Vector3.FORWARD) -> Main:
	var main: Main = boot_game()
	await steps(2)
	main.ozzie.controls_enabled = true
	place(main, at, facing)
	await steps(3)
	return main


func place(main: Main, at: Vector3, facing: Vector3) -> void:
	main.ozzie.reset()
	main.ozzie.controls_enabled = true
	main.ozzie.global_position = at
	main.ozzie.facing = facing.normalized()


## Waits for physics ticks of 1/60 s game time.
func steps(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func seconds(time: float) -> void:
	await steps(roundi(time * 60.0))
