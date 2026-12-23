## Optional rendered benchmark. Run via the battery's profile suite so it
## has a disposable player, a real graphics driver and a consistent window.
extends Node

const Main := preload("res://scenes/main.tscn")
const Content := preload("res://logic/core/content.gd")
const Scroll := preload("res://game/scroll_screen.gd")
const Run := preload("res://logic/path/scroll_run.gd")
const Finish := preload("res://tools/battery/finish.gd")


func _ready() -> void:
	# Give the baseline and devices with faster displays the same ceiling.
	Engine.max_fps = 60
	var main := Main.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	await _sample("menu")
	main._debug_jump("lava_scroll", 3, "")
	await get_tree().process_frame
	await get_tree().process_frame
	var crossing := main.screen as Scroll
	await _sample("roll prompt")
	crossing.rolled.emit()
	await get_tree().process_frame
	await _sample("rolling", true)
	while not crossing.choice.active:
		await get_tree().process_frame
	await _sample("stone question")
	main.menu.open()
	await _sample("paused")
	main.menu.close()

	var run := Run.new(Content.area("lava_scroll"), main._grade(Content.level_id("lava_caves", 3)), 7)
	for i in range(1, run.length()):
		if run.space_at(i).get("type") == "monster":
			run.pos = i
			break
	run.phase = Run.AWAIT_FIGHT
	var battle := Scroll.new()
	battle.setup(run, main.save, false)
	main._swap(battle)
	while not get_tree().has_group("combat_screen"):
		await get_tree().process_frame
	var fight := get_tree().get_first_node_in_group("combat_screen")
	while not fight.choice.active:
		await get_tree().process_frame
	await _sample("shield question")
	fight.choice._pick(fight.fight.attack.answer_index)
	await get_tree().create_timer(0.6, true, false, true).timeout
	await _sample("attack", true)
	await Finish.quit(get_tree(), 0)


func _sample(label: String, action := false) -> void:
	if not action:
		await get_tree().create_timer(1.2, true, false, true).timeout
	var duration := 1_000_000 if action else 2_000_000
	var start := Time.get_ticks_usec()
	var last := start
	var frames := Engine.get_frames_drawn()
	var calls := 0.0
	var intervals: Array[int] = []
	while Time.get_ticks_usec() - start < duration:
		await get_tree().process_frame
		var drawn := Engine.get_frames_drawn()
		if drawn == frames:
			continue  # The draw monitor holds its last value on skipped frames.
		frames = drawn
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var now := Time.get_ticks_usec()
		intervals.append(now - last)
		last = now
	var seconds := (Time.get_ticks_usec() - start) * 0.000001
	intervals.sort()
	var p95 := "n/a" if intervals.is_empty() else "%.2f ms" % (intervals[ceili(intervals.size() * 0.95) - 1] * 0.001)
	print("PROFILE %-16s %5.1f drawn FPS  %7.0f calls/s  p95 interval %s" % [
			label, intervals.size() / seconds, calls / seconds, p95])
