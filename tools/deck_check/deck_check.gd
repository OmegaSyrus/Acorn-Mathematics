## Steam Deck check (2026-12-27): the whole game with the Deck's buttons and
## screen, 1280x800 and a made-up gamepad, no touch, no mouse, no keys.
##
##  - a new player types a name on the game's own keyboard (Valve asks that no
##    screen needs a real one);
##  - on every screen, the d-pad reaches every button (a search from where the
##    hand starts, over up, down, left and right), nothing is cut off by the
##    16:10 screen, and B goes back where a finger's Back would;
##  - L1 and R1 turn the Shop's and the Scrapbook's tabs;
##  - A counts a roll's dots one after the other, and a crossing is played
##    from Play to the boss's door and past the boss with the pad alone.
##
##   godot --headless --path . res://tools/deck_check/deck_check.tscn -- --mobile-pacing
##   xvfb-run -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x800 res://tools/deck_check/deck_check.tscn -- --mobile-pacing --out=/tmp/deck
##   --part=screens or --part=play runs half of it; --level=4 plays another Level.
##   --part=touch (a window and xdotool only) plays with fingers instead, the
##       way Steam hands them over on a Deck: for each tap the mouse pointer
##       jumps to the spot and clicks in the same instant, with no real touch.
## Needs a new install (an empty user folder), like pad_check.
extends Node

const Finish := preload("res://tools/battery/finish.gd")
const MainScene := preload("res://scenes/main.tscn")
const Content := preload("res://logic/core/content.gd")
const Profiles := preload("res://logic/core/profiles.gd")
const ProfileStore := preload("res://game/profile_store.gd")
const PinScreen := preload("res://game/pin_screen.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const MapScreen := preload("res://game/map_screen.gd")
const DieView := preload("res://game/ui/die_view.gd")

const DIRS := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
## The Deck's screen in the game's units.
const DECK_VIEW := Vector2(864, 540)
## How fast the pad-only world plays (the presses keep a hand's pace).
const SPEED := 10.0

var out_dir := "/tmp/deck"
var part := "all"
var level := 1
var fingers := false  # --part=touch: real X clicks instead of the pad
var main: Node2D
var failures := 0
var checks := 0
var _shots := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--part="):
			part = arg.substr(7)
			fingers = part == "touch"
		elif arg.begins_with("--level="):
			level = int(arg.substr(8))
	get_window().size = Vector2i(1280, 800)
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(out_dir)
	main = MainScene.instantiate()
	add_child(main)
	await _frames(20)
	_check(get_viewport().get_visible_rect().size == DECK_VIEW, "the view is the Deck's: %s" % get_viewport().get_visible_rect().size)
	if fingers:
		await _new_player_touch()
	else:
		await _new_player()
	if part in ["all", "screens"]:
		await _screens()
	if part != "screens":
		await _play()
	print("DECK CHECK %s (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	Engine.time_scale = 1.0
	await Finish.quit(get_tree(), 1 if failures else 0)


# --- a new player ---------------------------------------------------------------

func _new_player() -> void:
	var s: Node2D = main.screen
	if not _check(_is("profile_edit_screen"), "a new install asks who plays (got %s)" % _where()):
		return
	await _press(JOY_BUTTON_A)
	_check(_is("profile_edit_screen") and s.step == 0 and PadCursor.shown, "the first press only shows the hand")
	await _cover("new player, picture")
	await _go(_named(s, "tile_4"))
	await _press(JOY_BUTTON_A)
	_check(s.picture == Profiles.PICTURES[4], "A picked a picture")
	await _go(_named(s, "next"))
	await _press(JOY_BUTTON_A)
	await _frames(6)
	_check(s.keys != null and s.keys.visible, "the letters open for the name")
	_check(_near(s, s.keys.key_rect("G")), "the hand starts on the letters")
	await _cover("new player, name")
	for c in "Zoe":
		await _type(s, c)
	_check(s.name_text == "Zoe", "typed Zoe with the pad (got %s)" % s.name_text)
	await _press(JOY_BUTTON_X)
	_check(s.name_text == "Zo", "X deletes a letter (got %s)" % s.name_text)
	await _type(s, "e")
	await _shot("name")
	await _press(JOY_BUTTON_B)
	_check(not s.keys.visible and s.step == 1, "B puts the letters away, not the step")
	await _go(_named(s, "field"))
	await _press(JOY_BUTTON_A)
	_check(s.keys.visible, "A on the name opens the letters again")
	await _press(JOY_BUTTON_B)
	await _cover("new player, name typed")
	await _go(_named(s, "next"))
	await _press(JOY_BUTTON_A)
	await _cover("new player, yes")
	await _go(_named(s, "next"))
	await _press(JOY_BUTTON_A)
	await _until(func(): return _is("map_screen"), 5.0)
	_check(_is("map_screen"), "Yes opened the main menu (got %s)" % _where())
	_check(str(ProfileStore.active()["nickname"]) == "Zoe", "the player is called Zoe")


func _new_player_touch() -> void:
	var s: Node2D = main.screen
	await _use(_named(s, "tile_4"))
	_check(s.picture == Profiles.PICTURES[4], "a tap picked a picture")
	await _use(_named(s, "next"))
	await _frames(6)
	_check(s.keys != null and s.keys.visible, "the letters open for the name")
	for c in "ZOE":
		await _use(_rect_of(s.keys, s.keys.key_rect(c)))
	_check(s.name_text == "Zoe", "typed Zoe with taps (got %s)" % s.name_text)
	await _use(_rect_of(s.keys, s.keys.key_rect("done")))
	_check(not s.keys.visible, "Done puts the letters away")
	await _use(_named(s, "next"))
	await _use(_named(s, "next"))
	await _until(func(): return _is("map_screen"), 5.0)
	_check(_is("map_screen"), "Yes opened the main menu (got %s)" % _where())
	_check(not PadCursor.shown, "no hand while fingers play")
	_check(Input.mouse_mode == Input.MOUSE_MODE_HIDDEN, "no mouse arrow after taps")


func _type(s: Node2D, c: String) -> void:
	await _go(_rect_of(s.keys, s.keys.key_rect(c.to_upper())))
	await _press(JOY_BUTTON_A)


func _named(s: Node2D, n: String) -> Rect2:
	for t in s.targets():
		if t["name"] == n:
			return _rect_of(s, t["rect"])
	_check(false, "%s has a target %s" % [_where(), n])
	return Rect2()


# --- every screen ------------------------------------------------------------------

func _screens() -> void:
	main.save["debug_unlock"] = true
	main.save["gems"] = 300
	# the main menu, its Level list, frame rate and reset question
	Profiles.set_pin(ProfileStore.roster, "5520")
	main.show_map()
	await _frames(10)
	await _cover("main menu")
	var m: Node2D = main.screen
	await _go(_rect_of(m, m.DIFF_RECT))
	await _press(JOY_BUTTON_A)
	_check(m.list_open, "A opened the Level list")
	await _cover("Level list")
	await _press(JOY_BUTTON_B)
	_check(not m.list_open and m.grade_id == 1, "B shut the Level list")
	await _go(_rect_of(m, m.reset_rect()))
	await _press(JOY_BUTTON_A)
	_check(m.asking, "A opened the reset question")
	await _cover("reset question")
	await _press(JOY_BUTTON_B)
	_check(not m.asking, "B said No")
	if main.frame_picker != null:
		await _go(_rect_of(m, m.RATE_RECT))
		await _press(JOY_BUTTON_A)
		_check(main.frame_picker.visible, "A opened the frame rate picker")
		await _cover("frame rate picker")
		await _press(JOY_BUTTON_B)
		_check(not main.frame_picker.visible, "B shut the frame rate picker")

	# who plays, profiles, PIN, Grown-ups
	await _visit("profile", main.show_profile, "profile_screen", "map_screen")
	await _visit("avatar", func(): main._show_avatar_pick(str(ProfileStore.active()["id"]), main.show_profile),
			"profile_edit_screen", "profile_screen")
	for n in ["Bo", "Ada", "Max", "Lily", "Finn"]:
		Profiles.add_child(ProfileStore.roster, 1800000000, n, "fox")
	await _visit("who is playing", func(): main.show_who(true), "who_screen", "map_screen")
	await _visit("children", func(): main.show_who(true, true), "who_screen", "grownups_screen")
	await _visit("edit a child", func(): main._show_edit(str(ProfileStore.active()["id"]), main._show_grown_ups_panel),
			"profile_edit_screen", "grownups_screen", false)
	var e: Node2D = main.screen
	await _go(_named(e, "field"))
	await _press(JOY_BUTTON_A)
	await _cover("edit a child, letters")
	await _press(JOY_BUTTON_B)
	_check(not e.keys.visible and _is("profile_edit_screen"), "B put the letters away")
	await _go(_named(e, "remove"))
	await _press(JOY_BUTTON_A)
	_check(e.dialog_open, "A opened the Remove question")
	await _cover("remove a child")
	await _press(JOY_BUTTON_B)
	_check(not e.dialog_open, "B left the Remove question")
	await _press(JOY_BUTTON_B)
	await _until(func(): return _is("grownups_screen"), 3.0)
	_check(_is("grownups_screen"), "B left the edit screen (got %s)" % _where())
	await _visit("Grown-ups", main._show_grown_ups_panel, "grownups_screen", "map_screen")
	await _visit("PIN", func(): main._show_pin(PinScreen.Mode.ENTER, func(_ok): main.show_map()), "pin_screen", "map_screen")
	await _visit("new PIN", func(): main._show_pin(PinScreen.Mode.SET, func(_ok): main.show_map()), "pin_screen", "map_screen")
	if main._family() != null:
		await _visit("Family", main.show_family, "family_screen", "grownups_screen")
	main.show_rest("daily")
	await _frames(8)
	await _cover("rest")
	main.show_map()
	await _frames(5)
	await _visit("Debug", main.show_debug, "debug_screen", "map_screen")

	# the Shop and the Scrapbook, tab by tab
	await _visit("Shop", main.show_store, "store_screen", "map_screen", false)
	var tabs := []
	for i in 4:
		tabs.append(str(main.screen.get("tab")))
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		await _cover("Shop tab %d" % (i + 2))
	_check(_different(tabs) >= 2, "R1 turned the Shop's tabs %s" % [tabs])
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	await _press(JOY_BUTTON_B)
	await _until(func(): return _is("map_screen"), 3.0)
	_check(_is("map_screen"), "B left the Shop (got %s)" % _where())
	await _visit("Scrapbook", main.show_book, "book_screen", "map_screen", false)
	var before := _hash()
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	await _cover("Scrapbook, next page")
	_check(DisplayServer.get_name() == "headless" or _hash() != before, "R1 turned the page")
	await _press(JOY_BUTTON_B)
	await _until(func(): return _is("map_screen"), 3.0)
	_check(_is("map_screen"), "B left the Scrapbook (got %s)" % _where())

	# the world map, the Arena, and each world's crossing and boss
	main.show_world_map()
	await _frames(20)
	await _until(func(): return main.screen.choice.active, 10.0)
	await _cover("world map")
	await _press(JOY_BUTTON_B)
	await _frames(10)
	_check(_is("map_screen") or main.menu.is_open, "B on the world map goes to the menu (got %s)" % _where())
	if main.menu.is_open:
		await _cover("game menu")
		await _press(JOY_BUTTON_B)
		_check(not main.menu.is_open, "B shut the game menu")
	main.save["book"] = main.save.get("book", {})
	main.show_map()
	await _frames(5)
	main.modes.arena()
	await _frames(10)
	if _is("arena_screen"):
		await _cover("Arena")
		await _press(JOY_BUTTON_B)
		await _until(func(): return _is("map_screen"), 3.0)
		_check(_is("map_screen"), "B left the Arena (got %s)" % _where())
	for wi in Content.worlds().size():
		var world: Dictionary = Content.worlds()[wi]
		if not world.has("area"):
			continue
		await _crossing(world, [1, 4, 6, 2, 9][wi % 5])


## The first roll of a crossing: Roll, the dice's dots, the stones, a far
## stone; then its boss's first question.
func _crossing(world: Dictionary, lv: int) -> void:
	var tag := "%s L%d" % [world["id"], lv]
	main._debug_jump(str(world["area"]), lv, "")
	await _frames(5)
	var s: ScrollScreen = main.screen
	await _until(func(): return s.tray_waiting, 30.0)
	await _frames(4)
	_check(_near(s, s.TRAY), tag + ": the hand is on Roll")
	await _press(JOY_BUTTON_A)
	await _until(func(): return s.choice.active, 30.0)
	await _frames(6)
	await _cover(tag + " stones", true)
	_check(_near(s.choice, s.choice._rect(s.choice.highlight)), tag + ": the hand is on the first stone")
	await _count_dice(tag)
	# every stone, also those past the edge
	var seen := {}
	for d in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		for i in s.choice.rects.size() + 6:
			for k in s.choice.rects.size():
				if _near(s.choice, s.choice.rects[k]) and _on_screen(PadCursor.pos):
					seen[k] = true
			await _press(d)
	_check(seen.size() == s.choice.rects.size(), "%s: the d-pad visited %d of %d stones" % [tag, seen.size(), s.choice.rects.size()])
	main._debug_jump(str(world["area"]), lv, "boss")
	await _frames(5)
	var f: FightScreen = main.screen
	await _until(func(): return f.choice.active, 30.0)
	await _frames(6)
	await _cover(tag + " boss", true)
	_check(_near(f.choice, f.choice._rect(f.choice.highlight)), tag + " boss: the hand is on a shield")
	await _count_dice(tag + " boss")
	await _press(JOY_BUTTON_START)
	_check(main.menu.is_open, tag + ": Start opened the menu")
	await _cover(tag + " game menu")
	await _press(JOY_BUTTON_B)
	_check(not main.menu.is_open, tag + ": B shut it")


## Puts the hand on the first dot with the d-pad, then A until every dot of
## every die is counted.
func _count_dice(tag: String) -> void:
	var dice := _dice()
	if dice.is_empty():
		return
	var want := 0
	for d in dice:
		want += d.pip_points().size()
	var first := _rect_of(dice[0], dice[0].pad_targets()[0])
	await _go(first)
	for i in want + 4:
		if _unlit() == 0:
			break
		await _press(JOY_BUTTON_A)
	_check(_unlit() == 0, "%s: A, A, A counted all %d dots (%d left)" % [tag, want, _unlit()])
	await _frames(20)


func _dice() -> Array:
	return main.find_children("*", "", true, false).filter(func(n):
		return n is DieView and n.is_visible_in_tree() and n.face_on and n.countable and n.cover == "" and not n.pad_targets().is_empty())


func _unlit() -> int:
	var n := 0
	for d in _dice():
		n += d.lit.filter(func(l): return not l).size()
	return n


## Opens a screen, checks its buttons, and (with leave) B back out of it.
func _visit(tag: String, open: Callable, screen_name: String, back_to: String, leave := true) -> void:
	open.call()
	await _frames(10)
	if not _check(_is(screen_name), "%s opened (got %s)" % [tag, _where()]):
		return
	await _cover(tag)
	if not leave:
		return
	await _press(JOY_BUTTON_B)
	await _until(func(): return _is(back_to), 3.0)
	_check(_is(back_to), "%s: B goes back to %s (got %s)" % [tag, back_to, _where()])


## Every target shows whole on the Deck's screen and the d-pad gets to it.
func _cover(tag: String, scrolls := false) -> void:
	await _frames(6)
	await _shot(tag)
	var vis := get_viewport().get_visible_rect()
	var list := []
	for t: Dictionary in PadCursor._found():
		var r: Rect2 = t["rect"]
		if t["shows"] and r.size.x >= vis.size.x and r.size.y >= vis.size.y:
			continue  # "tap anywhere"
		if t["shows"] and not list.any(func(o): return o.get_center().distance_to(r.get_center()) < 4.0):
			list.append(r)
	if not _check(not list.is_empty(), "%s: has something to press" % tag):
		return
	if not scrolls:
		_check(_cut().is_empty(), "%s: nothing is cut off by the screen %s" % [tag, _cut()])
	var start: Vector2 = PadCursor.pos
	var reached := {}
	var queue := [start]
	for k in list.size():
		if list[k].has_point(start):
			reached[k] = true
	while not queue.is_empty():
		PadCursor.pos = queue.pop_front()
		for d in DIRS:
			var to: Dictionary = PadCursor._nearest(list.map(func(r): return {"rect": r}), d)
			if to.is_empty():
				continue
			var k := list.find(to["rect"])
			if not reached.has(k):
				reached[k] = true
				queue.append(to["rect"].get_center())
	PadCursor.pos = start
	var missed := range(list.size()).filter(func(k): return not reached.has(k)).map(func(k): return list[k])
	_check(missed.is_empty(), "%s: the d-pad reaches all %d targets %s" % [tag, list.size(), missed])


## Targets that hang over the screen's edge, in the screen's units.
func _cut() -> Array:
	var vis := get_viewport().get_visible_rect().grow(0.5)
	var out := []
	var nodes := [PadCursor._modal()] if PadCursor._modal() != null else get_tree().root.find_children("*", "", true, false)
	for n in nodes:
		if not (n is CanvasItem) or not n.is_visible_in_tree():
			continue
		for r: Rect2 in PadCursor._targets_of(n):
			var at: Rect2 = PadCursor._xf(n) * r
			if at.size.x < vis.size.x and not vis.encloses(at) and not out.has(at):
				out.append(at)
	return out


# --- a whole world with the pad -----------------------------------------------------

func _play() -> void:
	var world: Dictionary = Content.worlds()[0]
	main.save["debug_unlock"] = true
	main.save["run"] = null
	main.save["difficulty"] = level
	main.play_grade = level
	main.show_map()
	await _frames(10)
	Engine.time_scale = SPEED
	await _use(_rect_of(main.screen, main.screen.PLAY_RECT))
	await _until(func(): return _is("world_map_screen") and main.screen.choice.active, 20.0)
	if not _check(_is("world_map_screen"), "Play opened the world map"):
		return
	await _use(_rect_of(main.screen, main.screen.node_rect(0)))
	await _until(func(): return main.screen is ScrollScreen, 20.0)
	if not _check(main.screen is ScrollScreen, "Lava Caves opened its crossing"):
		return
	var start := Time.get_ticks_msec()
	var moved := start
	var answers := 0
	while Time.get_ticks_msec() - start < 420000 and Time.get_ticks_msec() - moved < 40000:
		await _frames(2)
		if Engine.time_scale > 0.0:
			Engine.time_scale = SPEED
		var s = main.screen
		if s is WorldMapScreen:
			break
		var f: FightScreen = s if s is FightScreen else _fight_in(s)
		if f != null:
			if not f.choice.active:
				continue
			if f.retry_shown or f.door_alpha >= 0.0:
				await _use(_rect_of(f.choice, f.choice.rects[0]), true)
			elif f.fight != null and f.fight.attack != null:
				var a = f.fight.attack
				await _pick(f.choice, a.answer_index)
				answers += 1
			moved = Time.get_ticks_msec()
		elif s is ScrollScreen:
			if s.tray_waiting:
				if not fingers:
					await _frames(2)  # the hand looks around once a frame
					_soft(_near(s, s.TRAY), "the hand waits on Roll by itself")
				await _use(_rect_of(s, s.TRAY), true)
				moved = Time.get_ticks_msec()
			elif s.choice.active and s.run.problem.has("answer_index"):
				await _pick(s.choice, s.run.problem["answer_index"])
				answers += 1
				moved = Time.get_ticks_msec()
			elif s.hud_choice.active:
				await _frames(4)
				await _use(_rect_of(s.hud_choice, s.hud_choice.rects[0]), true)
				moved = Time.get_ticks_msec()
	_check(_is("world_map_screen"), "%s alone crossed %s at Level %d and beat its boss, %d answers in %d s (ended on %s)" % [
			"touch" if fingers else "the pad", world["id"], level, answers, (Time.get_ticks_msec() - start) / 1000, _where()])
	await _shot("after the boss")


## The answer with the d-pad, then A (and A again on Go).
func _pick(c, i: int) -> void:
	await _frames(3)
	if not c.active or i >= c.rects.size():
		return
	for tries in 3:
		if fingers:
			await _slide_to(c, i)
			await _use(_rect_of(c, c.rects[i]))
		else:
			await _to_stone(c, i)
			if not c.active:
				return
			await _press(JOY_BUTTON_A)
		if not (is_instance_valid(c) and c.active and c.confirm):
			return
		if c.chosen == i:
			if not fingers:
				_soft(_near(c, c.go_rect()), "the hand jumps to Go once a stone is picked")
			await _use(_rect_of(c, c.go_rect()), true)
			return


## To answer i: over the ones that show, then on past the screen's edge (the
## crossing scrolls).
func _to_stone(c, i: int) -> void:
	for tries in 24:
		if not c.active or i >= c.rects.size():
			return
		var r := _rect_of(c, c.rects[i])
		if r.has_point(PadCursor.pos) and _on_screen(PadCursor.pos):
			return
		# a stone the screen's edge cuts counts, as it does for the hand
		var vis := get_viewport().get_visible_rect()
		var showing := range(c.rects.size()).filter(func(k):
			return _rect_of(c, c.rects[k]).intersection(vis).size.x >= PadCursor.EDGE_SHOWS)
		if i in showing:
			await _go(r, true)
			continue
		var edge: int = showing.back() if i > showing.back() else showing.front()
		if not _near(c, c.rects[edge]):
			await _go(_rect_of(c, c.rects[edge]), true)
		await _press(JOY_BUTTON_DPAD_RIGHT if i > edge else JOY_BUTTON_DPAD_LEFT)


func _fight_in(s) -> FightScreen:
	if s is ScrollScreen:
		for c in s.find_children("*", "", true, false):
			if c is FightScreen and c.is_visible_in_tree():
				return c
	return null


# --- helpers ---------------------------------------------------------------------------

var _softs := {}


func _soft(ok: bool, what: String) -> void:
	if not ok and not _softs.has(what):
		_softs[what] = true
		_check(false, what)


func _check(ok: bool, what: String) -> bool:
	checks += 1
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1
	return ok


func _is(screen_name: String) -> bool:
	return main.screen != null and main.screen.get_script().resource_path.ends_with("/" + screen_name + ".gd")


func _where() -> String:
	return main.screen.get_script().resource_path.get_file() if main.screen != null else "nothing"


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(what: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


## A screen ignores taps for its first 300 ms (game/ui/choice_widget.gd), so
## A, B, X, L1 and R1 come at a hand's pace. The d-pad may go faster.
func _press(b: JoyButton) -> void:
	if not b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		await get_tree().create_timer(0.35, true, false, true).timeout
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)


## Walks the hand to rect (in the screen's units) with the d-pad.
func _go(r: Rect2, far := false) -> void:
	for i in 40:
		if r.has_point(PadCursor.pos):
			return
		var c := r.get_center()
		var best := JOY_BUTTON_DPAD_RIGHT
		# the button whose jump lands nearest (what a player sees at a glance)
		var from: Vector2 = PadCursor.pos
		var best_d := INF
		for b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			var d: Vector2 = PadCursor._dpad_vec(b)
			var to: Dictionary = PadCursor._nearest(PadCursor._found().filter(func(t): return t["shows"]), d)
			if not to.is_empty():
				var dist: float = to["rect"].get_center().distance_to(c)
				if dist < best_d:
					best_d = dist
					best = b
		if best_d >= from.distance_to(c) and i > 0:
			break
		await _press(best)
	if r.has_point(PadCursor.pos):
		return
	# not a straight walk: search the way over the targets, then press it
	var way := _way(r)
	for b in way:
		await _press(b)
	if not far:
		_check(r.has_point(PadCursor.pos), "%s: the d-pad walked to %s (stopped at %s)" % [_where(), r, PadCursor.pos])


func _way(r: Rect2) -> Array:
	var start: Vector2 = PadCursor.pos
	var list: Array = PadCursor._found().filter(func(t): return t["shows"])
	var queue := [[start, []]]
	var seen := {start.round(): true}
	var found := []
	while not queue.is_empty() and found.is_empty():
		var at: Array = queue.pop_front()
		for b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			PadCursor.pos = at[0]
			var to: Dictionary = PadCursor._nearest(list, PadCursor._dpad_vec(b))
			if to.is_empty():
				continue
			var p: Vector2 = to["rect"].get_center()
			if seen.has(p.round()):
				continue
			seen[p.round()] = true
			if r.has_point(p):
				found = at[1] + [b]
				break
			queue.append([p, at[1] + [b]])
	PadCursor.pos = start
	return found


## Presses what is at r: the pad walks there and presses A, or a finger taps.
## At a hand's pace, past the 300 ms a new screen ignores.
func _use(r: Rect2, soft := false) -> void:
	if fingers:
		await get_tree().create_timer(0.35, true, false, true).timeout
		_x(r.get_center(), ["mousedown", "1", "mouseup", "1"])
		await _frames(4)
		return
	await _go(r, soft)
	await _press(JOY_BUTTON_A)


## Slides a finger along the crossing until answer i is on the screen.
func _slide_to(c, i: int) -> void:
	for tries in 12:
		if not c.active or i >= c.rects.size():
			return
		var x := _rect_of(c, c.rects[i]).get_center().x
		var vis := get_viewport().get_visible_rect()
		if x > vis.position.x + 40.0 and x < vis.end.x - 40.0:
			return
		var from := Vector2(vis.end.x - 200.0, 300.0) if x > vis.end.x - 40.0 else Vector2(200.0, 300.0)
		var step := Vector2(-40.0 if x > vis.end.x - 40.0 else 40.0, 0.0)
		_x(from, ["mousedown", "1"])
		for k in 8:
			await _frames(2)
			_x(from + step * (k + 1), [])
		_x(from + step * 8, ["mouseup", "1"])
		await _frames(4)


## A finger on a Deck as X sees it: the pointer jumps to p (in the game's
## units) and the button does what then says, all at once.
func _x(p: Vector2, then: Array) -> void:
	var at := get_viewport().get_screen_transform() * p + Vector2(get_window().position)
	OS.execute("xdotool", ["mousemove", str(roundi(at.x)), str(roundi(at.y))] + then)


func _rect_of(n: CanvasItem, r: Rect2) -> Rect2:
	return n.get_global_transform_with_canvas() * r


## The hand is on r (in n's own units).
func _near(n: CanvasItem, r: Rect2) -> bool:
	return _rect_of(n, r).grow(2.0).has_point(PadCursor.pos)


func _on_screen(p: Vector2) -> bool:
	return get_viewport().get_visible_rect().has_point(p)


func _different(list: Array) -> int:
	var d := {}
	for x in list:
		d[x] = true
	return d.size()


func _hash() -> int:
	if DisplayServer.get_name() == "headless":
		return 0
	return hash(get_viewport().get_texture().get_image().get_data())


func _shot(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_shots += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d-%s.png" % [out_dir, _shots, tag.replace(" ", "-").replace(",", "")])
