extends Node
## Base class for test suites: `extends "res://tests/base_test.gd"`.
##
## The runner creates a fresh instance for every test method, adds it to the
## scene tree, and frees it afterwards. Children added with add_child() are
## therefore cleaned up automatically.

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
