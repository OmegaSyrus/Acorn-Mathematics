## Plays the real game from the main menu with a made-up gamepad only (no
## touch, no mouse, no keys): d-pad jumps, A taps, Start and B for the menu,
## the left stick glides the hand. For the PC (Windows and Linux) build.
##   godot --headless --path . res://tools/pad_check/pad_check.tscn
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##       res://tools/pad_check/pad_check.tscn -- --out=/tmp/pad
extends Node

const Finish := preload("res://tools/battery/finish.gd")
const MainScene := preload("res://scenes/main.tscn")

var out_dir := "/tmp/pad"
var main: Node2D
var failures := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(out_dir)
	main = MainScene.instantiate()
	add_child(main)
	await _frames(30)
	_check(not PadCursor.shown, "no hand before the pad is used")

	# A new install opens "make a player": a picture, then Next, with the pad.
	await _button(JOY_BUTTON_DPAD_DOWN)
	_check(PadCursor.shown, "a pad press shows the hand")
	for i in 6:
		var s: Node2D = main.screen
		if s.get_script().resource_path.ends_with("map_screen.gd") or not s.has_method("targets"):
			break
		var next = s.targets().filter(func(t): return t.get("name", "") in ["next", "save"])
		if next.is_empty():
			break
		await _walk_to(s, next[0]["rect"])
		await _button(JOY_BUTTON_A)
		await _frames(20)
	# The main menu: walk the hand to Play with the d-pad, then A.
	var map: Node2D = main.screen
	_check(map.get_script().resource_path.ends_with("map_screen.gd"), "main menu is showing")
	await _walk_to(map, map.buttons[0]["rect"])
	_shot("1-menu-play")
	await _button(JOY_BUTTON_A)
	await _frames(30)
	var wmap: Node2D = main.screen
	_check(wmap.get_script().resource_path.ends_with("world_map_screen.gd"), "A on Play opened the map")

	# The world map: Lava Caves.
	await _walk_to(wmap, wmap.node_rect(0))
	_shot("2-world-map")
	await _button(JOY_BUTTON_A)
	await _frames(30)
	var scroll: Node2D = main.screen
	if not scroll.get_script().resource_path.ends_with("scroll_screen.gd"):
		_check(false, "A on Lava Caves opened the crossing")
		await Finish.quit(get_tree(), 1)
		return
	_check(true, "A on Lava Caves opened the crossing")

	# The Roll box: the hand goes there by itself.
	var waited := 0
	while not scroll.tray_waiting and waited < 900:
		await _frames(1)
		waited += 1
	await _frames(3)
	_check(scroll.tray_waiting, "Roll box waits")
	_check(_on(scroll, scroll.TRAY), "the hand jumped to the Roll box")
	_shot("3-roll")
	await _button(JOY_BUTTON_A)
	waited = 0
	while not scroll.choice.active and waited < 900:
		await _frames(1)
		waited += 1
	await _frames(3)
	var c = scroll.choice
	_check(c.active, "A on Roll rolled and offered stones")
	_check(_on(c, c._rect(c.highlight)), "the hand jumped to the first stone")
	var picked := [-1]
	c.picked.connect(func(i): picked[0] = i)
	await get_tree().create_timer(0.4).timeout  # the 300 ms lockout after stones show
	var want := 0
	if c.rects.size() > 1:
		await _button(JOY_BUTTON_DPAD_RIGHT)
		want = 1
		_check(_on(c, c._rect(1)), "d-pad right jumped to the next stone")
	await _button(JOY_BUTTON_A)
	await _frames(3)
	_check(c.chosen == want and picked[0] == -1, "A on a stone selected it without picking")
	_check(_on(c, c.go_rect()), "the hand jumped to Go")
	_shot("4-go")
	await _button(JOY_BUTTON_A)
	await _frames(5)
	_check(picked[0] == want, "A on Go picked the stone")
	await _frames(60)

	# Start opens the in-game menu; the d-pad only reaches its buttons; B closes.
	var menu = main.menu
	await _button(JOY_BUTTON_START)
	await _frames(2)
	_check(menu.is_open and get_tree().paused, "Start opened the menu")
	for d in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN]:
		await _button(d)
		var on_menu: bool = _on(menu, menu.HOME_RECT) or _on(menu, menu.PLAY_RECT) or _on(menu, menu.RATE_RECT) or _on(menu, menu.QUIT_RECT)
		_check(on_menu, "d-pad stays on the menu's buttons")
	_check(menu.QUIT_RECT in menu.pad_targets(), "the PC menu has Quit")
	await _walk_to(menu, menu.QUIT_RECT)
	_shot("5-menu")
	await _button(JOY_BUTTON_B)
	await _frames(2)
	_check(not menu.is_open and not get_tree().paused, "B closed the menu")
	await _button(JOY_BUTTON_START)
	await _frames(2)
	await _walk_to(menu, menu.PLAY_RECT)
	await _button(JOY_BUTTON_A)
	await _frames(2)
	_check(not menu.is_open, "A on Play closed the menu")

	# Select+Start (MAXX's close hold) and a long Start leave the menu shut.
	for down in [true, false]:
		for b in ([JOY_BUTTON_BACK, JOY_BUTTON_START] if down else [JOY_BUTTON_START, JOY_BUTTON_BACK]):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			e.pressed = down
			Input.parse_input_event(e)
			await _frames(2)
	_check(not menu.is_open, "Select+Start does not open the menu")
	var st := InputEventJoypadButton.new()
	st.button_index = JOY_BUTTON_START
	st.pressed = true
	Input.parse_input_event(st)
	await get_tree().create_timer(0.8).timeout
	var st2 := st.duplicate()
	st2.pressed = false
	Input.parse_input_event(st2)
	await _frames(2)
	_check(not menu.is_open, "a long Start hold does not open the menu")

	# The left stick glides the hand; the mouse hides it.
	var before: Vector2 = PadCursor.pos
	await _axis(JOY_AXIS_LEFT_X, -1.0)
	await _frames(20)
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	_check(PadCursor.pos.x < before.x - 40.0, "left stick moved the hand left")
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(100, 100)
	mm.relative = Vector2(30, 0)
	Input.parse_input_event(mm)
	await _frames(2)
	_check(not PadCursor.shown, "the mouse hides the hand")

	print("PAD CHECK %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	await Finish.quit(get_tree(), 1 if failures else 0)


## Presses the d-pad toward rect (in node's coordinates) until the hand is on it.
func _walk_to(node: CanvasItem, r: Rect2) -> void:
	for i in 14:
		if _on(node, r):
			return
		var goal: Vector2 = node.get_global_transform_with_canvas() * r.get_center()
		var d: Vector2 = goal - PadCursor.pos
		var b := JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT
		if absf(d.y) > absf(d.x):
			b = JOY_BUTTON_DPAD_DOWN if d.y > 0 else JOY_BUTTON_DPAD_UP
		await _button(b)
	_check(_on(node, r), "d-pad reached %s" % str(r))


func _on(node: CanvasItem, r: Rect2) -> bool:
	return (node.get_global_transform_with_canvas() * r).grow(1).has_point(PadCursor.pos)


func _button(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		# the choice widget ignores picks for 300 ms after it shows
		await get_tree().create_timer(0.35 if b == JOY_BUTTON_A and down else 0.05, true, false, true).timeout
		await _frames(1)


func _axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	await _frames(1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
