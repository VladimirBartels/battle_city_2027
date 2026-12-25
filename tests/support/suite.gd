extends RefCounted
## Checks that the game scripts load, finds test files and runs their `test_*` methods.

const BaseTest: GDScript = preload("res://tests/support/base_test.gd")
const ErrorCollector: GDScript = preload("res://tests/support/error_collector.gd")

var test_count: int = 0
var failure_count: int = 0

var _tree: SceneTree
var _timeout_ms: int
var _errors: ErrorCollector = ErrorCollector.new()


func _init(tree: SceneTree, timeout_seconds: float) -> void:
	_tree = tree
	_timeout_ms = int(timeout_seconds * 1000.0)


## Loads all scripts from source_directory, then runs the tests from directory.
## Returns true if tests were found and there are no failures. Of `part_count` runs side by side each takes its files,
## and the first one, `part` 0, also the game scripts.
func run(directory: String, source_directory: String, part: int = 0, part_count: int = 1) -> bool:
	OS.add_logger(_errors)
	if part == 0:
		for path: String in find_scripts(source_directory):
			_check_source(path)
	var paths: PackedStringArray = find_scripts(directory, "test_")
	for index: int in range(part, paths.size(), part_count):
		await _run_file(paths[index])
	OS.remove_logger(_errors)
	if test_count == 0:
		print("No tests found: ", directory)
	print("Tests: %d, failures: %d" % [test_count, failure_count])
	return test_count > 0 and failure_count == 0


static func find_scripts(directory: String, prefix: String = "") -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in DirAccess.get_files_at(directory):
		if file.begins_with(prefix) and file.ends_with(".gd"):
			result.append(directory.path_join(file))
	for subdirectory: String in DirAccess.get_directories_at(directory):
		result.append_array(find_scripts(directory.path_join(subdirectory), prefix))
	result.sort()
	return result


# Otherwise a script that no test needs would stay unchecked: --import does not return errors.
func _check_source(path: String) -> void:
	# Bypasses the cache: an autoload is loaded before the error collector, and a repeated load() no longer reports the failure.
	var script: GDScript = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	var problems: PackedStringArray = _errors.take()
	if problems.is_empty() and script == null:
		problems.append("file does not load")
	if not problems.is_empty():
		_report(path, problems)


func _run_file(path: String) -> void:
	var script: GDScript = load(path) as GDScript
	var problems: PackedStringArray = _errors.take()
	if problems.is_empty():
		if script == null or not script.can_instantiate():
			problems.append("file does not load")
		elif not _extends_base_test(script):
			problems.append("file does not extend res://tests/support/base_test.gd")
	if not problems.is_empty():
		_report(path, problems)
		return
	var names: PackedStringArray = []
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not names.has(method_name):
			names.append(method_name)
	if names.is_empty():
		_report(path, ["file has no test_* methods"])
	for method_name: String in names:
		await _run_test(script, path, method_name)


func _run_test(script: GDScript, path: String, method_name: String) -> void:
	test_count += 1
	var test: BaseTest = script.new()
	test.tree = _tree
	# An array, not a bool: a lambda captures simple values by copy.
	var finished: Array[bool] = [false]
	var body: Callable = func() -> void:
		await test.call(method_name)
		finished[0] = true
	body.call()
	var deadline: int = Time.get_ticks_msec() + _timeout_ms
	while not finished[0] and Time.get_ticks_msec() < deadline:
		await _tree.process_frame
	# Deferred calls (call_deferred, queue_free) run at the end of the frame, while the test instance is still alive.
	await _tree.process_frame
	var problems: PackedStringArray = test.failures.duplicate()
	problems.append_array(_errors.take())
	if not finished[0]:
		problems.append("test did not finish within %d ms" % _timeout_ms)
	_report("%s :: %s" % [path, method_name], problems)


func _report(title: String, problems: PackedStringArray) -> void:
	if problems.is_empty():
		print("ok    ", title)
		return
	failure_count += 1
	print("FAIL  ", title)
	for problem: String in problems:
		print("      ", problem)


static func _extends_base_test(script: GDScript) -> bool:
	var base: Script = script.get_base_script()
	while base != null:
		if base == BaseTest:
			return true
		base = base.get_base_script()
	return false
