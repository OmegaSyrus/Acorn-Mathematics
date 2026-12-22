## Use the battery runner's disposable profile. Exercises the mobile policy
## on desktop, including the real roll and a fight nested in a crossing.
extends Node

const Main := preload("res://scenes/main.tscn")
const Content := preload("res://logic/core/content.gd")
const Scroll := preload("res://game/scroll_screen.gd")
const Run := preload("res://logic/path/scroll_run.gd")
const Finish := preload("res://tools/battery/finish.gd")

var failures := 0
var redraws := 0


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
	await _wait(2.2)
	_check(s.choice.active, "stone question ready")
	_rate(30, "thinking about stones")
	main.menu.draw.connect(_redrawn)
	s.overlay.draw.connect(_redrawn)
	s.choice.draw.connect(_redrawn)
	redraws = 0
	await _wait(0.2)
	_check(redraws == 0, "no empty overlay, menu button or unselected choice redraws")
	main.menu.open()
	await _wait(0.2)
	_rate(30, "paused")
	redraws = 0
	await _wait(0.2)
	_check(redraws == 0, "pause panel is still")
	main.menu.close()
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
	for layer in [crossing.back, crossing.world, crossing.hud]:
		layer.draw.connect(_redrawn)
	redraws = 0
	await _wait(3.0)
	var fight := get_tree().get_first_node_in_group("combat_screen")
	_check(redraws == 0 and not crossing.world.visible, "opaque fight hides crossing layers")
	_check(fight != null and fight.choice.active, "shield question ready")
	_rate(30, "thinking about shields")
	if fight != null and fight.choice.active:
		fight.choice._pick(fight.fight.attack.answer_index)
		await _wait(0.2)
		_rate(60, "combat resumes")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _redrawn() -> void:
	redraws += 1


func _rate(expected: int, label: String) -> void:
	_check(Engine.max_fps == expected and OS.low_processor_usage_mode == (expected < 60),
			"%s, target %d, got %d" % [label, expected, Engine.max_fps])


func _check(ok: bool, message: String) -> void:
	print(("ok   " if ok else "FAIL ") + message)
	if not ok:
		failures += 1
