## Taps the main menu's Level drop-down like a finger would (2026-12-13):
## open it, pick Level 3, open it again, tap outside (nothing changes).
##   xvfb-run -a godot --path . res://tools/menu_check/menu_level_check.tscn
extends Node2D

const SaveData := preload("res://logic/core/save_data.gd")
const MapScreen := preload("res://game/map_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")

var fails := 0


func _ready() -> void:
	InputSetup.register()
	var s := SaveData.new_profile("check")
	s["ellwynn_intro_seen"] = true
	s["difficulty"] = 1
	var m := MapScreen.new()
	var shown := {}
	for n in range(1, 11):
		shown[n] = {"id": n, "name": str(n), "available": true}
	m.setup(s, shown, "lava_scroll")
	add_child(m)
	await _wait(0.4)
	# a first mouse move so the window has the pointer (the first press
	# is lost otherwise under xvfb)
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(5, 5)
	Input.parse_input_event(mv)
	await _wait(0.1)
	await _tap(MapScreen.DIFF_RECT.get_center())
	_check(m.list_open, "tapping the Level box opens the list")
	_check(m._row_rect(0).size.y >= 56.0, "rows are at least 56 tall")
	await _wait(0.4)
	await _tap(m._row_rect(9).get_center())
	_check(not m.list_open, "picking a row closes the list")
	_check(m.grade_id == 10 and int(s["difficulty"]) == 10, "Level 10 picked and saved")
	await _wait(0.4)
	await _tap(MapScreen.DIFF_RECT.get_center())
	await _wait(0.4)
	await _tap(Vector2(200, 300))
	_check(not m.list_open, "a tap outside closes the list")
	_check(m.grade_id == 10, "a tap outside keeps the Level")
	print("menu level check: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails else 0)


func _tap(at: Vector2) -> void:
	# menu units to window pixels (the viewport stretches to the window)
	var p := get_viewport().get_screen_transform() * at
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1
