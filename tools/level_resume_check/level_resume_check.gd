## A world's saved crossing picks up again only at the menu's Level
## (Terrence 2026-12-19: "Level 1 lava crossing has 3 dice" was a Lava 2
## run kept from before Level 1 was picked). Exits 1 on a failure.
##   godot --headless --path . res://tools/level_resume_check/level_resume_check.tscn
extends Node2D

const Finish := preload("res://tools/battery/finish.gd")

const MainScene := preload("res://scenes/main.tscn")

var main: Node2D
var failures := 0


func _ready() -> void:
	main = MainScene.instantiate()
	add_child(main)
	await _frames(30)
	main.save["run"] = null
	await _enter(2)
	_check(int(main.save["run"].get("grade", 0)) == 12, "Level 2 starts a Lava 2 crossing")
	await _enter(2)
	_check(int(main.screen.run.grade.get("id", 0)) == 12, "the same Level picks its saved run up again")
	await _enter(1)
	_check(int(main.screen.run.grade.get("id", 0)) == 1, "picking Level 1 starts Lava 1, not the saved Lava 2")
	_check(main.screen.run.roll()["dice"].size() == 1, "Lava 1 rolls one die")
	print("level resume check: %d failures" % failures)
	await Finish.quit(get_tree(), 1 if failures > 0 else 0)


func _enter(level: int) -> void:
	main.play_grade = level
	main.area_id = "lava_scroll"
	main._enter_area()
	await _frames(30)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1
