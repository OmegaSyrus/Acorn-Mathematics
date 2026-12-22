## Probe (2026-11-17): real taps on the dice pips, in a fight and on the
## crossing, and a right pick; logs what Ellwynn plays for each.
##   godot --path . res://tools/voice_check/pip_probe.tscn
extends Node2D

const LevelLook := preload("res://logic/fight/level_look.gd")
const DieView := preload("res://game/ui/die_view.gd")
const Finish := preload("res://tools/battery/finish.gd")
const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const SeededRng := preload("res://logic/core/rng.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")


func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await get_tree().process_frame


func _tap_pips(dice: Array, label: String) -> void:
	for d in dice:
		if not d.visible:
			continue
		for p in d.pip_points():
			await _tap(get_viewport().get_final_transform() * (d.get_global_transform_with_canvas() * p))
			await get_tree().create_timer(0.15).timeout
			print("%s tap: playing=%s file=%s bubble=%s" % [label, Ellwynn.player.playing, Ellwynn._cur_file.get_file(), Ellwynn.bubble])


func _ready() -> void:
	InputSetup.register()
	var f := FightScreen.new()
	f.setup(SeededRng.new(78), 2, "blorp", false, false)
	add_child(f)
	while not f.choice.active:
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	print("fight dice ", f.fight.attack.dice)
	await _tap_pips(f.dice, "fight")
	print("fight bubble after taps: '", f.bubble, "'")
	var atk = f.fight.attack
	f.choice.picked.emit(atk.answer_index)
	var heard := []
	for i in 60:
		await get_tree().create_timer(0.05).timeout
		var n: String = Ellwynn._cur_file.get_file()
		if Ellwynn.player.playing and (heard.is_empty() or heard[-1] != n):
			heard.append(n)
	print("fight right pick (answer ", atk.answer, "): ", heard)
	f.queue_free()
	Ellwynn.stop_voice()
	var run := ScrollRun.new(Content.area("lava_scroll"), Content.levels()[1], 2)
	var s := ScrollScreen.new()
	s.setup(run, {"gems": 6}, false)
	add_child(s)
	await get_tree().create_timer(0.5).timeout
	s.rolled.emit()
	while not s.choice.active:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	await _tap_pips(s.dice, "crossing")
	await _check_take_away(s)
	s.queue_free()
	await get_tree().process_frame
	await _check_later_counts(14)
	await _check_later_counts(15)
	await Finish.quit(get_tree(), 0)


## A crossing without a black result die. Tap red first, then count up
## to two, back to zero and try taking one more away.
func _check_take_away(s: ScrollScreen) -> void:
	s.signed = false
	for i in 2:
		var d: DieView = s.dice[i]
		d.visible = true
		d.position = Vector2(390 + 160 * i, 100)
		d.slip = i == 1
		d.show_still(3)
		d.countable = true
	for step in [[1, 0, 0], [0, 0, 1], [0, 1, 2], [1, 0, 1], [1, 1, 0], [1, 2, 0]]:
		var d: DieView = s.dice[step[0]]
		var point: Vector2 = d.pip_points()[step[1]]
		await _tap(get_viewport().get_final_transform() * (d.get_global_transform_with_canvas() * point))
		var total := DieView.lit_signed(s.dice)
		if total != step[2]:
			push_error("Tap %s gave %d" % [step, total])
		if step != [1, 0, 0] and Ellwynn._cur_file != Ellwynn._number_file(step[2]):
			push_error("Tap %s played %s" % [step, Ellwynn._cur_file])


## Use real tap events after the old voice cut-off, including a red die
## in the Level 5 boss fight. Verify the actual number audio after each tap.
func _check_later_counts(id: int) -> void:
	var lv: Dictionary = Content.levels()[id]
	var run := ScrollRun.new(Content.area("lava_scroll"), lv, 32)
	while not run.checkpoint():
		if run.phase == ScrollRun.AWAIT_FIGHT:
			run.resolve_fight(true)
		else:
			var p := run.roll()
			run.choose(p.answer_index)
	var s := ScrollScreen.new()
	s.setup(run, {"gems": 6}, false)
	add_child(s)
	await get_tree().create_timer(0.4).timeout
	s.rolled.emit()
	while not s.choice.active:
		await get_tree().process_frame
	await _spoken_sum(s.dice, lv.num, run.problem.answer)
	s.queue_free()
	await get_tree().process_frame
	var f := FightScreen.new()
	f.setup(SeededRng.new(152), lv.boss.fight.grade, "skeleton_dragon", false, true)
	f.fight.set_math(lv.boss.fight)
	LevelLook.apply(f.fight, lv, true)
	add_child(f)
	while not f.choice.active:
		await get_tree().process_frame
	await _spoken_sum(f.dice, lv.num, f.fight.attack.answer)
	f.queue_free()
	await get_tree().process_frame


func _spoken_sum(dice: Array, level: int, answer: int) -> void:
	await get_tree().create_timer(0.5).timeout
	var total := 0
	for d in dice:
		if not d.visible:
			continue
		if level == 4 and d == dice[0]:
			if d.cover != "numeral":
				push_error("Missing starting numeral")
			total = d.value
			continue
		if not d.countable or d.cover != "" or (level == 5 and d.numeral_alpha < 0.99):
			push_error("Missing number or dots")
		for p in d.pip_points():
			await _tap(get_viewport().get_final_transform() * (d.get_global_transform_with_canvas() * p))
			total += -1 if d.slip else 1
			if DieView.lit_signed(dice) != total or Ellwynn._cur_file != Ellwynn._number_file(total):
				push_error("Level %d expected %d, heard %s" % [level, total, Ellwynn._cur_file])
	if total != answer:
		push_error("Count did not reach the answer")
	print("Level %d count ended at %d" % [level, total])
