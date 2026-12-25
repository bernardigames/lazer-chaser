extends SceneTree
## Headless test runner.
##
##     godot --headless --path . -s tests/run_tests.gd [-- <name filter>...]
##
## Filters match suite or test names, for example `-- test_ozzie jump_arc`. The game
## clock runs SPEED_UP times faster with the same 1/60 s physics step, so
## results match real play.
##
## Finds test_*.gd files under tests/ and runs every test_* method in them.
## Exits with 0 only if at least one test ran and all of them passed. A test
## fails on a failed check, any engine or script error logged while it runs,
## a timeout, or if it makes no checks at all.

const BaseTest: GDScript = preload("res://tests/base_test.gd")
const TEST_ROOT: String = "res://tests"
const TEST_TIMEOUT_MSEC: int = 30_000
const SPEED_UP: int = 12


## Collects errors, which Godot otherwise prints without affecting the exit code.
class ErrorCollector:
	extends Logger

	var _errors: PackedStringArray = []
	var _mutex: Mutex = Mutex.new()

	# The engine may call this from any thread.
	func _log_error(
		_function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text: String = code if rationale.is_empty() else rationale
		_mutex.lock()
		_errors.append("error logged: %s (%s:%d)" % [text, file, line])
		_mutex.unlock()

	## Returns the errors logged since the last call.
	func take() -> PackedStringArray:
		_mutex.lock()
		var taken: PackedStringArray = _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return taken


var _passed: int = 0
var _failed: int = 0
var _finished: bool = false
var _collector: ErrorCollector = ErrorCollector.new()


func _initialize() -> void:
	OS.add_logger(_collector)
	Engine.physics_ticks_per_second = 60 * SPEED_UP
	Engine.max_physics_steps_per_frame = 32
	Engine.time_scale = SPEED_UP
	# The root window only enters the tree on the first frame.
	await process_frame

	_report("(startup)", _collector.take(), false)
	var paths: PackedStringArray = _find_test_files(TEST_ROOT)
	for path: String in paths:
		await _run_file(path)
	if paths.is_empty():
		_report("(discovery)", ["no test_*.gd files found in %s" % TEST_ROOT])

	print("\nResults: %d passed, %d failed" % [_passed, _failed])
	# Let the audio thread drop its last sounds before the engine shuts down.
	await create_timer(0.25, true, false, true).timeout
	OS.remove_logger(_collector)
	quit(0 if _failed == 0 and _passed > 0 else 1)


func _find_test_files(directory: String) -> PackedStringArray:
	var paths: PackedStringArray = []
	for file: String in DirAccess.get_files_at(directory):
		if file.begins_with("test_") and file.ends_with(".gd"):
			paths.append(directory.path_join(file))
	for child: String in DirAccess.get_directories_at(directory):
		paths.append_array(_find_test_files(directory.path_join(child)))
	paths.sort()
	return paths


func _is_selected(label: String) -> bool:
	var filters: PackedStringArray = OS.get_cmdline_user_args()
	for filter: String in filters:
		if label.contains(filter):
			return true
	return filters.is_empty()


func _run_file(path: String) -> void:
	var suite: String = path.trim_prefix(TEST_ROOT + "/")
	var script: GDScript = load(path) as GDScript
	var load_errors: PackedStringArray = _collector.take()
	if script == null or not script.can_instantiate():
		load_errors.append("script could not be loaded")
	elif not _extends_base_test(script):
		load_errors.append("script must extend res://tests/base_test.gd")
	if not load_errors.is_empty():
		_report(suite, load_errors)
		return

	var methods: PackedStringArray = []
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not methods.has(method_name):
			methods.append(method_name)
	if methods.is_empty():
		_report(suite, ["no test_* methods found"])
	for method_name: String in methods:
		if _is_selected("%s::%s" % [suite, method_name]):
			await _run_test(script, suite, method_name)


func _extends_base_test(script: GDScript) -> bool:
	var base: Script = script.get_base_script()
	while base != null:
		if base == BaseTest:
			return true
		base = base.get_base_script()
	return false


func _run_test(script: GDScript, suite: String, method_name: String) -> void:
	var started: int = Time.get_ticks_msec()
	var test: BaseTest = script.new()
	root.add_child(test)

	# Not awaited directly: a test stuck on a signal, or aborted by a script
	# error after an await, never returns.
	_finished = false
	_call_test(test, method_name)
	var deadline: int = Time.get_ticks_msec() + TEST_TIMEOUT_MSEC
	var errors: PackedStringArray = _collector.take()
	while not _finished and errors.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
		errors.append_array(_collector.take())

	var failures: PackedStringArray = test.failures.duplicate()
	if not _finished and errors.is_empty():
		failures.append("timed out after %d ms" % TEST_TIMEOUT_MSEC)
	elif _finished and errors.is_empty() and test.check_count == 0:
		failures.append("made no checks")

	# Free the test, and catch errors from its cleanup too.
	paused = false
	test.queue_free()
	await process_frame
	await process_frame
	failures.append_array(errors)
	failures.append_array(_collector.take())
	_report("%s::%s (%.1f s)" % [suite, method_name, (Time.get_ticks_msec() - started) / 1000.0], failures)


func _call_test(test: BaseTest, method_name: String) -> void:
	@warning_ignore("redundant_await")
	await test.call(method_name)
	_finished = true


func _report(label: String, failures: PackedStringArray, count_pass: bool = true) -> void:
	if failures.is_empty():
		if count_pass:
			_passed += 1
			print("PASS  %s" % label)
		return
	_failed += 1
	print("FAIL  %s" % label)
	for failure: String in failures:
		print("      - %s" % failure)
