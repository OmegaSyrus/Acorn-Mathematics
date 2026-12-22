## Use the battery runner's disposable profile. Exercises the mobile policy
## on desktop, including the real roll and a fight nested in a crossing.
extends Node

const Main := preload("res://scenes/main.tscn")
const Content := preload("res://logic/core/content.gd")
const Scroll := preload("res://game/scroll_screen.gd")
const Run := preload("res://logic/path/scroll_run.gd")
const Finish := preload("res://tools/battery/finish.gd")
const Pacing := preload("res://game/frame_pacing.gd")

var failures := 0
var redraws := 0
var simulating_action := false


class PowerService:
	var enabled := false

	func isPowerSaveMode() -> bool:
		return enabled


class GameService:
	var mode := 0

	func getGameMode() -> int:
		return mode


func _ready() -> void:
	var previous := Engine.max_fps
	var low := OS.low_processor_usage_mode
	var main := Main.instantiate()
	add_child(main)
	if main.pacing == null:
		_check(false, "run with -- --mobile-pacing")
	else:
		await _exercise(main)
	main.queue_free()
	await get_tree().process_frame
	_check(Engine.max_fps == previous and OS.low_processor_usage_mode == low, "engine settings restored")
	await Finish.quit(get_tree(), 1 if failures else 0)


func _exercise(main: Node) -> void:
	# The first frame's real-time delta can include loading the project.
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait(0.8)
	_rate(30, "animated menu")
	await _settings(main)
	main._debug_jump("lava_scroll", 3, "")
	await _wait(0.8)
	var s := main.screen as Scroll
	_check(s != null and s.tray_waiting, "roll prompt")
	if s == null:
		return
	_rate(30, "thinking before roll")
	var touch := InputEventScreenTouch.new()
	touch.position = get_viewport().get_screen_transform() * s.get_global_transform_with_canvas() * s.TRAY.get_center()
	touch.pressed = true
	Input.parse_input_event(touch)
	await _wait(0.12)
	_rate(60, "touch wakes the scene")
	var up := touch.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.72)
	_check(not s.tray_waiting, "roll accepted")
	_rate(60, "dice tumble after the input boost expires")
	await _settled_question(s.choice)
	_check(s.choice.active, "stone question ready")
	_rate(30, "thinking about stones")
	main.menu.draw.connect(_redrawn)
	s.overlay.draw.connect(_redrawn)
	s.choice.draw.connect(_redrawn)
	redraws = 0
	await _wait(0.2)
	_check(redraws == 0, "no empty overlay, menu button or unselected choice redraws")
	await _tap(main.menu, main.menu.button_rect(get_viewport()).get_center())
	await _wait(0.2)
	_rate(30, "paused")
	redraws = 0
	await _wait(0.2)
	_check(redraws == 0, "pause panel is still")
	await _tap(main.menu, main.menu.RATE_RECT.get_center())
	_check(main.frame_picker.visible and get_tree().paused, "pause menu opens frame picker")
	await _choose(main, 90)
	_check(get_tree().paused and main.menu.is_open and s.choice.active, "picking keeps the turn paused")
	await _tap(main.menu, main.menu.PLAY_RECT.get_center())
	_check(not get_tree().paused and s.choice.active, "resuming keeps the same question")
	_rate(90, "chosen frame limit on resume")
	main.pacing.select_rate(60)
	await _wait(0.6)
	main.pacing.life._notification(NOTIFICATION_APPLICATION_PAUSED)
	await _wait(0.25)
	_rate(10, "background")
	main.pacing.life._notification(NOTIFICATION_APPLICATION_RESUMED)
	await _wait(0.3)
	_rate(30, "back to the question")
	# Enter combat through the saved-fight path, without replaying a level.
	var run := Run.new(Content.area("lava_scroll"), main._grade(Content.level_id("lava_caves", 3)), 7)
	for i in range(1, run.length()):
		if run.space_at(i).get("type") == "monster":
			run.pos = i
			break
	run.phase = Run.AWAIT_FIGHT
	var crossing := Scroll.new()
	crossing.setup(run, main.save, false)
	main._swap(crossing)
	await _wait(1.0)
	_rate(60, "combat windup")
	var deadline := Time.get_ticks_msec() + 5000
	while not get_tree().has_group("combat_screen") and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	for layer in [crossing.back, crossing.world, crossing.hud]:
		layer.draw.connect(_redrawn)
	redraws = 0
	var fight := get_tree().get_first_node_in_group("combat_screen")
	if fight != null:
		await _settled_question(fight.choice)
	_check(redraws == 0 and not crossing.world.visible, "opaque fight hides crossing layers")
	_check(fight != null and fight.choice.active, "shield question ready")
	_rate(30, "thinking about shields")
	if fight != null and fight.choice.active:
		fight.choice._pick(fight.fight.attack.answer_index)
		await _wait(0.2)
		_rate(60, "combat resumes")


## Software rendering can stretch a windup. Start the idle interval when
## the actual question appears, with one frame for pacing to observe it.
func _settled_question(choice: Node) -> void:
	var deadline := Time.get_ticks_msec() + 12_000
	while not choice.active and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await get_tree().process_frame
	await _wait(Pacing.SETTLE_MS / 1000.0 + 0.25)


func needs_fast_frames() -> bool:
	return simulating_action


func _settings(main: Node) -> void:
	var p: Pacing = main.pacing
	_check(p.preference == Pacing.NATIVE and p.target(true) == 0, "fresh device defaults to native")
	var power := PowerService.new()
	var game := GameService.new()
	p._power_manager = power
	p._game_manager = game
	var menu = main.screen
	# Keep the player in motion across multiple input and OS events. On a
	# software renderer, even a few frames can outlast a single tap boost.
	p.show_screen(self)
	simulating_action = true
	await _tap(menu, menu.RATE_RECT.get_center())
	_check(main.frame_picker.visible, "main menu opens frame picker")
	await _choose(main, 120)
	_rate(120, "explicit active limit")
	_check(Pacing.saved_rate() == 120, "setting persisted on device")
	power.enabled = true
	p._next_check = 0
	await _wait(0.1)
	_rate(30, "system power saving during action", false)
	simulating_action = false
	await _wait(0.8)
	_rate(15, "system power saving while waiting")
	simulating_action = true
	await _tap(menu, menu.RATE_RECT.get_center())
	await _choose(main, 45)
	_rate(30, "system saver still applies to a new choice", false)
	_check(Pacing.saved_rate() == 45, "temporary saver leaves preference intact")
	power.enabled = false
	game.mode = 3
	p._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait(0.1)
	_rate(30, "Android game battery mode also limits play", false)
	game.mode = 0
	p._notification(NOTIFICATION_APPLICATION_RESUMED)
	await _wait(0.08)
	_rate(45, "system saver off restores the latest choice")
	await _wait(0.4)
	await _tap(menu, menu.RATE_RECT.get_center())
	await _choose(main, Pacing.SAVER)
	_rate(30, "manual saver while active", false)
	simulating_action = false
	await _wait(0.8)
	_rate(15, "manual saver while thinking")
	await _tap(menu, menu.RATE_RECT.get_center())
	await _tap(main.frame_picker, main.frame_picker.BACK.get_center())
	_check(not main.frame_picker.visible and p.preference == Pacing.SAVER, "Back leaves the preference alone")
	await _wait(0.4)
	simulating_action = true
	await _tap(menu, menu.RATE_RECT.get_center())
	await _choose(main, Pacing.NATIVE)
	_rate(0, "native removes the game limit", false)
	p.show_screen(menu)
	simulating_action = false
	p.select_rate(60)


func _choose(main: Node, rate: int) -> void:
	var picker = main.frame_picker
	await _tap(picker, picker.option_rect(Pacing.OPTIONS.find(rate)).get_center())
	_check(not picker.visible and main.pacing.preference == rate, "picked %d" % rate)


func _tap(ci: CanvasItem, point: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = pressed
		e.position = get_viewport().get_screen_transform() * ci.get_global_transform_with_canvas() * point
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _redrawn() -> void:
	redraws += 1


func _rate(expected: int, label: String, low := expected == 30 or expected == 15 or expected == 10) -> void:
	_check(Engine.max_fps == expected and OS.low_processor_usage_mode == low,
			"%s, target %d, got %d" % [label, expected, Engine.max_fps])


func _check(ok: bool, message: String) -> void:
	print(("ok   " if ok else "FAIL ") + message)
	if not ok:
		failures += 1
