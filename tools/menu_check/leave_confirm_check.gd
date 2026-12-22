## Taps the in-game menu like a finger would (Terrence 2026-12-18): mid-fight
## "Main Menu" asks "Leave the game?" first; No goes back to playing, Yes
## leaves. Where nothing is lost (ask_first off) it leaves at once. Saves
## stills of the menu and the question to /tmp/leave_confirm_*.png.
##   xvfb-run -a godot --path . res://tools/menu_check/leave_confirm_check.tscn
extends Node2D

const GameMenu := preload("res://game/ui/game_menu.gd")
const InputSetup := preload("res://game/input_setup.gd")

var fails := 0
var homes := 0
var menu: GameMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.3, 0.2, 0.15))
	menu = GameMenu.new()
	menu.home.connect(func(): homes += 1)
	add_child(menu)
	menu.ask_first = true
	await _frames(10)
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(5, 5)
	Input.parse_input_event(mv)
	await _frames(3)
	var button := GameMenu.button_rect(get_viewport()).get_center()
	await _tap(button)
	_check(menu.is_open and get_tree().paused, "the menu button opens the menu and pauses")
	await _shot("menu")
	await _tap(GameMenu.HOME_RECT.get_center())
	_check(menu.asking and menu.is_open and homes == 0, "Main Menu mid-fight asks first")
	await _shot("question")
	await _tap(GameMenu.NO_RECT.get_center())
	_check(not menu.is_open and not get_tree().paused and homes == 0, "No goes back to playing")
	await _tap(button)
	_check(menu.is_open and not menu.asking, "the menu opens again without the question")
	await _tap(GameMenu.HOME_RECT.get_center())
	await _tap(Vector2(100, 500))
	_check(not menu.is_open and homes == 0, "a tap outside the question keeps playing")
	await _tap(button)
	await _tap(GameMenu.HOME_RECT.get_center())
	await _tap(GameMenu.YES_RECT.get_center())
	_check(not menu.is_open and not get_tree().paused and homes == 1, "Yes leaves for the main menu")
	menu.ask_first = false
	await _tap(button)
	await _tap(GameMenu.HOME_RECT.get_center())
	_check(not menu.is_open and homes == 2, "with nothing to lose Main Menu leaves at once")
	print("leave confirm check: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails else 0)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _frames(4)
	get_viewport().get_texture().get_image().save_png("/tmp/leave_confirm_%s.png" % name)


func _tap(at: Vector2) -> void:
	var p := get_viewport().get_screen_transform() * at
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		Input.parse_input_event(e)
		await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1
