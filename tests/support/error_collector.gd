extends Logger
## Собирает ошибки движка и скриптов: сам GDScript перехватить их не может.

var _mutex: Mutex = Mutex.new()
var _errors: PackedStringArray = []


## Возвращает накопленные ошибки и очищает список.
func take() -> PackedStringArray:
	_mutex.lock()
	var result: PackedStringArray = _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return result


# Движок может вызвать этот метод из любого потока.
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
	_mutex.lock()
	_errors.append("%s (%s:%d)" % [code if rationale.is_empty() else rationale, file, line])
	_mutex.unlock()
