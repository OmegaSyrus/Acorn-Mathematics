## Counts every engine and script error while a battery check runs, so a
## check fails on a script error even when the game carries on after it.
##   var errors := ErrorCatcher.install()
##   ... play ...
##   errors.report()  # prints them; errors.count() > 0 means FAIL
## Errors from the engine's audio or display backends that a cloud runner
## always prints (no sound card, no GPU) are ignored by IGNORE.
extends Logger

const IGNORE := [
	"ALSA", "PulseAudio", "audio driver", "AudioDriver", "XOpenIM",
	"Your video card drivers seem not to support", "--rendering-driver",
]

var _lock := Mutex.new()
var _errors: Array[String] = []


static func install():
	var c = load("res://tools/battery/error_catcher.gd").new()
	OS.add_logger(c)
	return c


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var msg := "%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function]
	for ig in IGNORE:
		if ig in msg:
			return
	if not script_backtraces.is_empty():
		msg += "\n        " + script_backtraces[0].format(8).replace("\n", "\n        ")
	_lock.lock()
	if _errors.size() < 200:
		_errors.append(msg)
	_lock.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


func count() -> int:
	_lock.lock()
	var n := _errors.size()
	_lock.unlock()
	return n


func take() -> Array[String]:
	_lock.lock()
	var out := _errors.duplicate()
	_lock.unlock()
	return out


func report(prefix := "") -> int:
	var errs := take()
	for e in errs:
		print("%sERROR %s" % [prefix, e])
	return errs.size()
