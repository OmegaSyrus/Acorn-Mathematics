## Plays one world for a gameplay montage, from the main menu, with real
## touch events and a finger dot (like autopilot.gd, updated for the menus of
## 0.59: a named child, Play, the world map, crossings with a miniboss
## partway, the boss duel, back to the world map).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 --resolution 1280x720 \
##       --write-movie out.avi --fixed-fps 30 res://tools/demo/montage.tscn \
##       -- --world=0 --level=1 --seed=2 [--wrong]
## --world is the row on the world map (0 Lava .. 4 Space). --wrong picks
## one wrong stone and one wrong shield on purpose.
extends Node2D

const MainScene := preload("res://scenes/main.tscn")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const MapScreen := preload("res://game/map_screen.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const ProfileStore := preload("res://game/profile_store.gd")
const SaveStore := preload("res://game/save_store.gd")

const THINK_S := 0.6
const GLIDE_S := 0.4

var world := 0
var level := 1
var wrong := false
var max_s := 420.0
var finger: Node2D
var finger_pos := Vector2(480, 300)
var finger_down := false
var ripple := 0.0
var main: Node2D
var _elapsed := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world="):
			world = arg.substr(8).to_int()
		elif arg.begins_with("--level="):
			level = arg.substr(8).to_int()
		elif arg == "--wrong":
			wrong = true
		elif arg.begins_with("--max="):
			max_s = arg.substr(6).to_float()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	finger = Node2D.new()
	layer.add_child(finger)
	finger.draw.connect(_draw_finger)
	# a named child, so the first-run create flow is skipped
	ProfileStore.load_roster()
	ProfileStore.finish_setup("Robin", "")
	_run()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > max_s:
		print("MONTAGE time limit")
		get_tree().quit()
	ripple = maxf(0.0, ripple - delta * 2.5)
	finger.queue_redraw()


func _draw_finger() -> void:
	if ripple > 0.0:
		finger.draw_arc(finger_pos, 22.0 + (1.0 - ripple) * 30.0, 0, TAU, 32, Color(1, 1, 1, ripple), 3.0)
	var r := 13.0 if finger_down else 16.0
	finger.draw_circle(finger_pos, r + 3.0, Color(0, 0, 0, 0.45))
	finger.draw_circle(finger_pos, r, Color(1, 1, 1, 0.85 if finger_down else 0.6))


func _run() -> void:
	main = MainScene.instantiate()
	add_child(main)
	move_child(main, 0)
	main.save["debug_unlock"] = true
	main.save["difficulty"] = level
	main.play_grade = level
	await _wait(0.5)
	main.show_map()
	await _wait(3.0)
	# Play on the main menu
	await _tap_at(main.screen, MapScreen.PLAY_RECT.get_center())
	await _wait(1.5)
	var w = main.screen
	if w is WorldMapScreen:
		await _wait(1.0)
		await _tap_at(w.choice, w.choice.rects[world].get_center())
	var stone_turn := 0
	var wrong_stone_done := not wrong
	var wrong_shield_done := not wrong
	var left_map := false
	while true:
		await get_tree().process_frame
		var s = main.screen
		_mark_state(s)
		if s is WorldMapScreen:
			if left_map:
				print("MONTAGE back on the world map")
				await _wait(4.0)
				get_tree().quit()
				return
			continue
		left_map = true
		var f: FightScreen = s if s is FightScreen else (_fight_in(s) if s is ScrollScreen else null)
		if f != null:
			if f.choice.active:
				await _wait(THINK_S + 0.4)
				if f.choice.active and f.is_inside_tree():
					var pick := 0
					var retry: bool = f.choice.rects.size() == 1 and f.choice.rects[0] == FightScreen.RETRY_RECT
					if not retry and f.fight != null and f.fight.attack != null:
						pick = f.fight.attack.answer_index
						if not wrong_shield_done:
							wrong_shield_done = true
							pick = (pick + 1) % f.fight.attack.choices.size()
					await _pick_with_go(f.choice, pick)
			continue
		if not (s is ScrollScreen):
			continue
		if s.tray_waiting:
			await _wait(THINK_S)
			if s.tray_waiting:
				await _tap_at(s.hud, s.TRAY.get_center() + Vector2(0, 50))
			continue
		if s.choice.active:
			stone_turn += 1
			await _wait(THINK_S + 0.5)
			if not s.choice.active:
				continue
			var pick: int = s.run.problem["answer_index"]
			if not wrong_stone_done and stone_turn == 2:
				wrong_stone_done = true
				var n: int = s.run.problem["choices"].size()
				pick = (pick + n - 1) % n if pick > 0 else 1
			await _tap_choice(s.choice, pick)
			await _wait(0.35)
			if s.choice.active:
				await _tap_at(s.choice, s.choice.go_rect().get_center())
			continue
		if s.hud_choice.active:
			await _wait(1.0)
			await _tap_choice(s.hud_choice, 0)


var _last_state := ""


## Prints "MARK <frame> <state>" when the screen changes, so the montage
## script can cut each part out of the recording.
func _mark_state(s) -> void:
	var st := "other"
	if s is WorldMapScreen:
		st = "worldmap"
	elif s is FightScreen:
		st = "boss" if s.is_boss else "duel"
	elif s is ScrollScreen:
		var f := _fight_in(s)
		if f == null:
			st = "crossing"
		elif f.in_crossing:
			st = "miniboss"
		else:
			st = "fight"
	if st != _last_state:
		_last_state = st
		print("MARK %d %s" % [Engine.get_process_frames(), st])


func _fight_in(s: Node) -> FightScreen:
	for c in s.get_children():
		if c is FightScreen:
			return c
	return null


func _pick_with_go(choice, index: int) -> void:
	await _tap_choice(choice, index)
	await _wait(0.35)
	if choice.active and choice.confirm:
		await _tap_at(choice, choice.go_rect().get_center())


func _tap_choice(choice, index: int) -> void:
	var r: Rect2 = choice.rects[index] if index < choice.rects.size() else choice.rects[0]
	await _tap_at(choice, r.get_center())


func _tap_at(ci: CanvasItem, local: Vector2) -> void:
	await _glide(ci.get_global_transform_with_canvas() * local)
	_touch(true, finger_pos)
	await _wait(0.12)
	_touch(false, finger_pos)
	await _wait(0.2)


func _glide(to: Vector2) -> void:
	var from := finger_pos
	var tw := create_tween()
	tw.tween_method(func(t: float): finger_pos = from.lerp(to, t), 0.0, 1.0, GLIDE_S) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func _touch(pressed: bool, at: Vector2) -> void:
	finger_down = pressed
	if pressed:
		ripple = 1.0
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = pressed
	e.position = get_viewport().get_final_transform() * at
	Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
