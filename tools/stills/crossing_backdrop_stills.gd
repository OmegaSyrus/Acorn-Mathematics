## Stills of each world's Level 1 crossing with the stones offered (Terrence
## 2026-12-13): the backdrop fills the screen to the top, the dice and talk
## boxes are see-through, and the talk box asks with the world's own word
## ("Which rock is safe?", "Which tussock is safe?" ...). Also checks the
## words.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/stills/crossing_backdrop_stills.tscn -- --shots=DIR
extends Node2D

const MainScene := preload("res://scenes/main.tscn")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const Content := preload("res://logic/core/content.gd")
const WorldTheme := preload("res://game/ui/world_theme.gd")

const WORDS := {"lava_caves": "rock", "crystal_mines": "stalagmite", "bog": "tussock",
		"mushroom_forest": "mushroom", "space": "star"}

var main: Node2D
var shot_dir := "/tmp/crossing-backdrop"
var failures := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.substr(8)
	DirAccess.make_dir_recursive_absolute(shot_dir)
	Engine.time_scale = 3.0
	main = MainScene.instantiate()
	add_child(main)
	await _frames(30)
	for w in Content.worlds():
		var id := str(w["id"])
		_check(WorldTheme.stone_word(id) == WORDS.get(id, "?"), "%s says %s" % [id, WORDS.get(id, "?")])
		await _shoot(id, Content.area(w["area"]))
	print("crossing backdrop stills: %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func _shoot(world: String, area: Dictionary) -> void:
	main._debug_jump(str(area["id"]), 1, "")
	await _frames(20)
	var roll_shot := false
	var t := 0
	while t < 20000:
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
				f.choice.picked.emit(f.fight.attack.answer_index)
			continue
		if s.tray_waiting:
			if not roll_shot and world == "bog":
				roll_shot = true
				await _frames(20)
				_save(world + "-roll")
			s.rolled.emit()
		elif s.offering and s.choice.active and s.run.rolls >= 2:
			await _frames(60)
			_check(s.bubble == "Which %s\nis safe?" % WORDS[world], "%s talk box: %s" % [world, s.bubble.replace("\n", " ")])
			_save(world + "-stones")
			return
		elif s.choice.active and s.run.problem.has("answer_index"):
			s.choice.picked.emit(int(s.run.problem["answer_index"]))
		elif s.hud_choice.active:
			s.hud_choice.picked.emit(0)
	_check(false, "%s: never offered the stones" % world)


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join(name + ".png"))


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
