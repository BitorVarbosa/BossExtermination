class_name AutoplayErrors
extends Logger
## The autoplay tool's engine log capture (M17 integration; ARCHITECTURE §13): installed with OS.add_logger for the
## whole soak, it keeps every engine or script error and every warning (push_warning included) the game logs while a
## run plays, so the tool can fail the run that logged it. tests/test_runner.gd ignores warnings; the autoplay does not:
## a warning from the replay's reconciliation or a module's safety net means the presentation and the simulation
## disagreed somewhere, which is exactly what a whole-run soak is there to find. Thread-safe (the engine may log from
## any thread).

var _messages: PackedStringArray = PackedStringArray()
var _mutex := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
	var text := rationale if not rationale.is_empty() else code
	var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
	_mutex.lock()
	_messages.append("%s %s (%s:%d %s)" % [kind, text, file.get_file(), line, function])
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## The messages logged since the last call, in order (the list is emptied).
func take() -> PackedStringArray:
	_mutex.lock()
	var out := _messages.duplicate()
	_messages.clear()
	_mutex.unlock()
	return out
