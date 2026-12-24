extends SceneTree
## Запуск тестов: tools/test.sh. Параметры после `--`:
## --dir=<каталог> (по умолчанию res://tests), --source-dir=<каталог> (по умолчанию res://game):
## скрипты, которые должны загружаться без ошибок, --timeout=<секунд на тест> (по умолчанию 10),
## --done-file=<путь>: создать этот файл, если прогон дошёл до конца.

var _completed: bool = false


func _initialize() -> void:
	_run()


# Тест мог сам вызвать quit(): без этого прерванный запуск выглядел бы успешным.
func _finalize() -> void:
	if not _completed:
		print("Запуск тестов прерван")
		quit(1)


func _run() -> void:
	var directory: String = "res://tests"
	var source_directory: String = "res://game"
	var timeout_seconds: float = 10.0
	var done_file: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--dir="):
			directory = argument.trim_prefix("--dir=")
		elif argument.begins_with("--source-dir="):
			source_directory = argument.trim_prefix("--source-dir=")
		elif argument.begins_with("--timeout="):
			timeout_seconds = argument.trim_prefix("--timeout=").to_float()
		elif argument.begins_with("--done-file="):
			done_file = argument.trim_prefix("--done-file=")
		else:
			print("Неизвестный параметр: ", argument)
			quit(1)
			return
	# Не preload: при ошибке в suite.gd этот скрипт не загрузился бы, а Godot вышел бы с кодом 0.
	var suite_script: GDScript = load("res://tests/support/suite.gd") as GDScript
	if suite_script == null or not suite_script.can_instantiate():
		quit(1)
		return
	# Первый кадр: дерево сцены готово к работе тестов.
	await process_frame
	var suite: RefCounted = suite_script.new(self, timeout_seconds)
	var passed: bool = await suite.call("run", directory, source_directory)
	_completed = true
	if not done_file.is_empty():
		FileAccess.open(done_file, FileAccess.WRITE).close()
	quit(0 if passed else 1)
