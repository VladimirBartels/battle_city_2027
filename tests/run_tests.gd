extends SceneTree
## Runs the tests: tools/test.sh. Options after `--`:
## --dir=<directory> (default res://tests), --source-dir=<directory> (default res://game):
## scripts that must load without errors, --timeout=<seconds per test> (default 10),
## --frames=<number>: the same as in `--fixed-fps`, then clocks follow the frames and nothing waits in real time,
## --part=<number>/<count>: only every so many-th test file, counted from 1, to run several processes side by side,
## --done-file=<path>: create this file if the run got to the end.

var _completed: bool = false


func _initialize() -> void:
	_run()


# A test could call quit() itself: without this an aborted run would look successful.
func _finalize() -> void:
	if not _completed:
		print("Test run aborted")
		quit(1)


func _run() -> void:
	var directory: String = "res://tests"
	var source_directory: String = "res://game"
	var timeout_seconds: float = 10.0
	var done_file: String = ""
	var part: PackedStringArray = ["1", "1"]
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--dir="):
			directory = argument.trim_prefix("--dir=")
		elif argument.begins_with("--source-dir="):
			source_directory = argument.trim_prefix("--source-dir=")
		elif argument.begins_with("--timeout="):
			timeout_seconds = argument.trim_prefix("--timeout=").to_float()
		elif argument.begins_with("--part="):
			part = argument.trim_prefix("--part=").split("/")
		elif argument.begins_with("--frames="):
			# By its path: the runner also runs in projects without the game, see `test_runner.gd`.
			(load("res://game/game_clock.gd") as GDScript).call("follow_frames", argument.trim_prefix("--frames=").to_int())
		elif argument.begins_with("--done-file="):
			done_file = argument.trim_prefix("--done-file=")
		else:
			print("Unknown option: ", argument)
			quit(1)
			return
	# Not preload: with an error in suite.gd this script would not load, and Godot would exit with code 0.
	var suite_script: GDScript = load("res://tests/support/suite.gd") as GDScript
	if suite_script == null or not suite_script.can_instantiate():
		quit(1)
		return
	# First frame: the scene tree is ready for the tests.
	await process_frame
	var suite: RefCounted = suite_script.new(self, timeout_seconds)
	var passed: bool = await suite.call("run", directory, source_directory, part[0].to_int() - 1, part[1].to_int())
	_completed = true
	if not done_file.is_empty():
		FileAccess.open(done_file, FileAccess.WRITE).close()
	# The last sounds end, see `Main.EXIT_DELAY_MSEC`.
	OS.delay_msec(100)
	quit(0 if passed else 1)
