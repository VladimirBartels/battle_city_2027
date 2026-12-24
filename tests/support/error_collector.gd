extends Logger
## Collects engine and script errors: GDScript itself cannot catch them.

var _mutex: Mutex = Mutex.new()
var _errors: PackedStringArray = []


## Returns the collected errors and clears the list.
func take() -> PackedStringArray:
	_mutex.lock()
	var result: PackedStringArray = _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return result


# The engine may call this method from any thread.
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
