extends RefCounted
## Проверяет загрузку скриптов игры, находит тестовые файлы и выполняет их методы `test_*`.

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


## Загружает все скрипты из source_directory, затем выполняет тесты из directory.
## Возвращает true, если тесты нашлись и ошибок нет.
func run(directory: String, source_directory: String) -> bool:
	OS.add_logger(_errors)
	for path: String in find_scripts(source_directory):
		_check_source(path)
	for path: String in find_scripts(directory, "test_"):
		await _run_file(path)
	OS.remove_logger(_errors)
	if test_count == 0:
		print("Тесты не найдены: ", directory)
	print("Тестов: %d, ошибок: %d" % [test_count, failure_count])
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


# Скрипт, который не нужен ни одному тесту, иначе остался бы непроверенным: --import ошибок не возвращает.
func _check_source(path: String) -> void:
	# Мимо кэша: autoload загружается раньше сборщика ошибок, а повторный load() о поломке уже не сообщает.
	var script: GDScript = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	var problems: PackedStringArray = _errors.take()
	if problems.is_empty() and script == null:
		problems.append("файл не загружается")
	if not problems.is_empty():
		_report(path, problems)


func _run_file(path: String) -> void:
	var script: GDScript = load(path) as GDScript
	var problems: PackedStringArray = _errors.take()
	if problems.is_empty():
		if script == null or not script.can_instantiate():
			problems.append("файл не загружается")
		elif not _extends_base_test(script):
			problems.append("файл не наследует res://tests/support/base_test.gd")
	if not problems.is_empty():
		_report(path, problems)
		return
	var names: PackedStringArray = []
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not names.has(method_name):
			names.append(method_name)
	if names.is_empty():
		_report(path, ["в файле нет методов test_*"])
	for method_name: String in names:
		await _run_test(script, path, method_name)


func _run_test(script: GDScript, path: String, method_name: String) -> void:
	test_count += 1
	var test: BaseTest = script.new()
	test.tree = _tree
	# Массив, а не bool: лямбда захватывает простые значения по копии.
	var finished: Array[bool] = [false]
	var body: Callable = func() -> void:
		await test.call(method_name)
		finished[0] = true
	body.call()
	var deadline: int = Time.get_ticks_msec() + _timeout_ms
	while not finished[0] and Time.get_ticks_msec() < deadline:
		await _tree.process_frame
	# Отложенные вызовы (call_deferred, queue_free) выполняются в конце кадра, пока экземпляр теста ещё жив.
	await _tree.process_frame
	var problems: PackedStringArray = test.failures.duplicate()
	problems.append_array(_errors.take())
	if not finished[0]:
		problems.append("тест не завершился за %d мс" % _timeout_ms)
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
