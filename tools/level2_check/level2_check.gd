## Level 2 in the real game (the ramp sheet, Terrence 2026-12-14): for each
## world, a Level 2 crossing roll after the warm-up, a monster fight and the
## boss duel. The check taps every green pip, then every red one, as a child
## would, and wants the black result die after the "=" to end on the answer.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/level2_check/level2_check.tscn -- --shots=DIR
## --shots saves a still of each step: <world>-crossing-green (green pips
## tapped), <world>-crossing (all tapped), <world>-fight, <world>-boss.
extends Node2D

const Finish := preload("res://tools/battery/finish.gd")

const MainScene := preload("res://scenes/main.tscn")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const Content := preload("res://logic/core/content.gd")

var main: Node2D
var failures := 0
var shot_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.substr(8)
	Engine.time_scale = 4.0
	main = MainScene.instantiate()
	add_child(main)
	await _frames(30)
	for w in Content.worlds():
		var area := Content.area(w["area"])
		await _crossing(str(w["id"]), str(area["id"]))
		main._debug_jump(str(area["id"]), 2, "boss")
		await _frames(20)
		var f = main.screen
		await _fight_taps(f, str(w["id"]) + "-boss")
	print("level 2 check: %d failures" % failures)
	await Finish.quit(get_tree(), 1 if failures > 0 else 0)


## Taps the pips of every shown die whose sign matches (green: not slip).
func _tap(dice: Array, red: bool) -> void:
	for d in dice:
		if not d.visible or d.slip != red or not d.countable:
			continue
		for i in d.lit.size():
			d.light_pip(i)
			var n := 0
			for l in d.lit:
				if l:
					n += 1
			d.pip_tapped.emit(n)
			await _frames(6)


func _crossing(world: String, area_id: String) -> void:
	main._debug_jump(area_id, 2, "")
	await _frames(20)
	var rolled_ok := false
	var fought := false
	var t := 0
	while t < 40000 and not (rolled_ok and fought):
		await get_tree().process_frame
		t += 1
		var s = main.screen
		if not (s is ScrollScreen):
			continue
		var f: FightScreen = null
		for c in s.get_children():
			if c is FightScreen:
				f = c
		if f != null:
			if f.choice.active and not f.retry_shown:
				if not fought and not f.is_duel:
					fought = true
					await _fight_taps(f, world + "-fight")
				f.choice.picked.emit(f.fight.attack.answer_index)
			continue
		if s.tray_waiting:
			s.rolled.emit()
		elif s.choice.active and s.run.problem.has("answer_index"):
			if not rolled_ok and s.run.rolls > 3 and s.signed:
				rolled_ok = true
				await _landed(s.dice)
				await _tap(s.dice, false)
				await _frames(20)
				_shot(world + "-crossing-green")
				var green := 0
				for d in s.dice:
					if d.visible and not d.slip:
						green += d.value
				_check(s.result.value == green, "%s crossing: the black die shows the green pips (%d, want %d)" % [world, s.result.value, green])
				await _tap(s.dice, true)
				await _frames(30)
				_shot(world + "-crossing")
				_check(s.result.value == int(s.run.problem["answer"]),
						"%s crossing: the black die ends on the answer (%d, want %d)" % [world, s.result.value, int(s.run.problem["answer"])])
			s.choice.picked.emit(int(s.run.problem["answer_index"]))
		elif s.hud_choice.active:
			s.hud_choice.picked.emit(0)
	_check(rolled_ok, "%s: a Level 2 roll after the warm-up" % world)
	_check(fought, "%s: a monster fight" % world)


func _fight_taps(f, name: String) -> void:
	if not (f is FightScreen):
		_check(false, name + ": no fight screen")
		return
	var t := 0
	while not f.choice.active and t < 2000:
		await get_tree().process_frame
		t += 1
	await _landed(f.dice)
	_check(f.signed, name + ": a take-away swing")
	await _tap(f.dice, false)
	await _tap(f.dice, true)
	await _frames(30)
	_shot(name)
	_check(f.result.value == int(f.fight.attack.answer),
			"%s: the black die ends on the answer (%d, want %d, dice %s)" % [name, f.result.value, int(f.fight.attack.answer), str(f.fight.attack.dice)])


## Waits for the shown dice to land face on and take taps.
func _landed(dice: Array) -> void:
	var t := 0
	while t < 2000:
		var ok := true
		for d in dice:
			if d.visible and not (d.face_on and d.countable):
				ok = false
		if ok:
			break
		await get_tree().process_frame
		t += 1
	await _frames(10)


func _shot(name: String) -> void:
	if shot_dir == "":
		return
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join(name + ".png"))


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
