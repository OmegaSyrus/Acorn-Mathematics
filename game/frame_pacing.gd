## The mobile frame budget follows the foreground screen. Only the rate of
## rendering changes. Input, timers, speech and simulation keep their clocks.
extends Node

signal changed

const AppLife := preload("res://game/app_life.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const SETTINGS := "user://frame_rate.cfg"
# Native uses the display clock (Android frame pacing / desktop VSync).
const NATIVE := 0
const SAVER := -1
const OPTIONS := [NATIVE, SAVER, 30, 45, 60, 90, 120, 144]
const AMBIENT := 30
const SAVER_ACTION := 30
const SAVER_AMBIENT := 15
const BACKGROUND := 10
const SETTLE_MS := 450
const IDLE_MS := 120_000
const POWER_CHECK_MS := 3_000
const GAME_MODE_BATTERY := 3

var life: AppLife
var preference := NATIVE
var system_saver := false
var _power_manager: Object
var _game_manager: Object
var _next_check := 0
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
	preference = saved_rate()
	if Engine.has_singleton("AndroidRuntime"):
		var context = Engine.get_singleton("AndroidRuntime").getApplicationContext()
		if context != null:
			_power_manager = context.getSystemService("power")
			# Unknown services return null on tablets predating Android 12.
			_game_manager = context.getSystemService("game")
	_boost()
	_process(0.0)


## Local to this display, independent of child profiles and family sync.
static func saved_rate() -> int:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS) == OK:
		var value = settings.get_value("display", "fps", NATIVE)
		if value is int and value in OPTIONS:
			return value
	return NATIVE


func select_rate(rate: int) -> void:
	if rate not in OPTIONS:
		return
	preference = rate
	var settings := ConfigFile.new()
	settings.set_value("display", "fps", preference)
	if settings.save(SETTINGS) != OK:
		push_warning("Could not save the frame rate for the next launch.")
	_boost()
	changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_next_check = 0


func _check_power() -> void:
	var enabled: bool = (_power_manager != null and _power_manager.isPowerSaveMode()) or (
			_game_manager != null and _game_manager.getGameMode() == GAME_MODE_BATTERY)
	if enabled != system_saver:
		system_saver = enabled
		changed.emit()


func target(active: bool) -> int:
	if system_saver or preference == SAVER:
		return SAVER_ACTION if active else SAVER_AMBIENT
	return preference if active else AMBIENT


func _exit_tree() -> void:
	Engine.max_fps = _previous_fps
	OS.low_processor_usage_mode = _previous_low
	if _manage_display and not _keep_on:
		DisplayServer.screen_set_keep_on(true)


## The controller's hand is gliding over a screen that is otherwise still.
## Through the tree, so the unit tests load this without the autoloads.
func _hand_moves() -> bool:
	var pad := get_node_or_null("/root/PadCursor")
	return pad != null and pad.moving()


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
	var active := false
	if life.paused:
		_next_check = 0
	else:
		if now >= _next_check:
			_check_power()
			_next_check = now + POWER_CHECK_MS
		if not get_tree().paused:
			if (_is_animating.is_valid() and _is_animating.call()) or _hand_moves():
				_last_activity = now
			active = now - _last_activity < SETTLE_MS
	# Protect thinking time, then let the tablet use its own screen timeout.
	# Ambient animation alone shouldn't hold a forgotten game awake forever.
	if _manage_display:
		var keep := not life.paused and now - _last_activity < IDLE_MS
		if keep != _keep_on:
			_keep_on = keep
			DisplayServer.screen_set_keep_on(keep)
	# Respect a lower device/test cap. Low processor mode skips presentation
	# when nothing has changed, including on the frozen pause panel.
	var cap := BACKGROUND if life.paused else target(active)
	if _previous_fps > 0 and (cap == NATIVE or cap > _previous_fps):
		cap = _previous_fps
	if Engine.max_fps != cap:
		Engine.max_fps = cap
	if OS.low_processor_usage_mode != (not active):
		OS.low_processor_usage_mode = not active
