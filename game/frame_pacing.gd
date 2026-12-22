## The mobile frame budget follows the foreground screen. Only the rate of
## rendering changes. Input, timers, speech and simulation keep their clocks.
extends Node

const AppLife := preload("res://game/app_life.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const ACTION := 60
const AMBIENT := 30
const BACKGROUND := 10
const SETTLE_MS := 450
const IDLE_MS := 120_000

var life: AppLife
var _is_animating := Callable()
var _last_activity := 0
var _previous_fps := 0
var _previous_low := false
var _manage_display := false
var _keep_on := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_previous_fps = Engine.max_fps
	_previous_low = OS.low_processor_usage_mode
	_manage_display = OS.has_feature("mobile") and DisplayServer.screen_is_kept_on()
	_keep_on = _manage_display
	_boost()


func _exit_tree() -> void:
	Engine.max_fps = _previous_fps
	OS.low_processor_usage_mode = _previous_low
	if _manage_display and not _keep_on:
		DisplayServer.screen_set_keep_on(true)


func show_screen(next: Node) -> void:
	_is_animating = Callable(next, &"needs_fast_frames") if next.has_method(&"needs_fast_frames") else Callable()
	_boost()


func _input(event: InputEvent) -> void:
	if Pointer.is_drag(event) or Pointer.is_press(event) or (event.is_action_type() and event.is_pressed()):
		_boost()


func _boost() -> void:
	_last_activity = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var rate := AMBIENT
	if life.paused:
		rate = BACKGROUND
	elif not get_tree().paused:
		if _is_animating.is_valid() and _is_animating.call():
			_last_activity = now
		if now - _last_activity < SETTLE_MS:
			rate = ACTION
	# Protect thinking time, then let the tablet use its own screen timeout.
	# Ambient animation alone shouldn't hold a forgotten game awake forever.
	if _manage_display:
		var keep := rate != BACKGROUND and now - _last_activity < IDLE_MS
		if keep != _keep_on:
			_keep_on = keep
			DisplayServer.screen_set_keep_on(keep)
	# Respect a lower device/test cap. Low processor mode skips presentation
	# when nothing has changed, including on the frozen pause panel.
	var cap := mini(rate, _previous_fps) if _previous_fps > 0 else rate
	if Engine.max_fps != cap:
		Engine.max_fps = cap
	if OS.low_processor_usage_mode != (rate != ACTION):
		OS.low_processor_usage_mode = rate != ACTION
