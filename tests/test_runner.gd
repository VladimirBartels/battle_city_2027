extends "res://tests/support/base_test.gd"
## Checks the runner's exit codes: a separate Godot process on temporary test files.

const HEADER: String = "extends \"res://tests/support/base_test.gd\"\n"


func test_passing_test_exits_with_zero() -> void:
	_check_exit("func test_a() -> void:\n\tawait tree.process_frame\n\tcheck(true, \"\")\n", 0, "Tests: 1, failures: 0")


func test_failed_check_is_reported() -> void:
	_check_exit("func test_a() -> void:\n\tcheck_eq(1, 2, \"sum\")\n", 1, "sum: got 1, expected 2")


func test_syntax_error_is_reported() -> void:
	_check_exit("func test_a( -> void:\n", 1, "FAIL")


func test_runtime_error_is_reported() -> void:
	_check_exit("func test_a() -> void:\n\tvar node: Node = null\n\tnode.get_name()\n", 1, "FAIL")


func test_hanging_await_is_reported() -> void:
	_check_exit("signal never\nfunc test_a() -> void:\n\tawait never\n", 1, "did not finish")


func test_quit_inside_test_is_reported() -> void:
	_check_exit("func test_a() -> void:\n\ttree.quit(0)\n\tawait tree.create_timer(1.0).timeout\n", 1, "aborted")


func test_error_in_deferred_call_is_reported() -> void:
	_check_exit("func test_a() -> void:\n\t_fail.call_deferred()\nfunc _fail() -> void:\n\tpush_error(\"deferred\")\n", 1, "      deferred")


func test_file_without_test_methods_is_reported() -> void:
	_check_exit("func helper() -> void:\n\tpass\n", 1, "file has no test_* methods")


func test_no_tests_is_reported() -> void:
	_check_files({}, 1, "No tests found")


func test_broken_game_script_is_reported() -> void:
	_check_files({
		"tests/test_sample.gd": HEADER + "func test_a() -> void:\n\tpass\n",
		"game/core/broken.gd": "extends RefCounted\nfunc (\n",
	}, 1, "game/core/broken.gd")


# Autoloads come only from project.godot, so a separate project with a copy of the runner is needed.
func test_broken_autoload_is_reported() -> void:
	var files: Dictionary[String, String] = {
		"project.godot": FileAccess.get_file_as_string("res://project.godot")
				+ "\n[autoload]\n\nBroken=\"*res://game/broken.gd\"\n",
		"game/broken.gd": "extends Node\nfunc (\n",
		"tests/test_sample.gd": HEADER + "func test_a() -> void:\n\tpass\n",
	}
	for path: String in ["tests/run_tests.gd", "tests/support/base_test.gd", "tests/support/error_collector.gd", "tests/support/suite.gd"]:
		files[path] = FileAccess.get_file_as_string("res://" + path)
	_check_files(files, 1, "FAIL  res://game/broken.gd")


func test_file_without_base_is_reported() -> void:
	_check_exit("func test_a() -> void:\n\tpass\n", 1, "does not extend", "extends RefCounted\n")


func _check_exit(body: String, expected_code: int, expected_text: String, header: String = HEADER) -> void:
	# The nested directory also checks the recursive search.
	_check_files({"tests/nested/test_sample.gd": header + body}, expected_code, expected_text)


## Files are created in a temporary directory. If project.godot is among them, the directory runs as a separate project.
func _check_files(files: Dictionary[String, String], expected_code: int, expected_text: String) -> void:
	var directory: DirAccess = DirAccess.create_temp("battle_city_tests")
	var root: String = directory.get_current_dir()
	for path: String in ["tests/", "game/"] + files.keys():
		directory.make_dir_recursive(path.get_base_dir())
	for path: String in files:
		var file: FileAccess = FileAccess.open(root.path_join(path), FileAccess.WRITE)
		file.store_string(files[path])
		file.close()
	var is_project: bool = files.has("project.godot")
	var prefix: String = "res://" if is_project else root + "/"
	var output: Array[String] = []
	var code: int = OS.execute(OS.get_executable_path(), [
		"--headless", "--path", root if is_project else ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/run_tests.gd", "--", "--dir=" + prefix + "tests",
		"--source-dir=" + prefix + "game", "--timeout=1",
	], output, true)
	var text: String = "".join(output)
	check_eq(code, expected_code, "exit code")
	check(text.contains(expected_text), "output does not contain '%s':\n%s" % [expected_text, text])
