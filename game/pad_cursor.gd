## Controller play for PC (Windows and Linux), on top of touch and mouse.
## A hand cursor shows while a gamepad is in use. Every screen already takes
## taps, so the cursor taps for the child: A presses and lets go where the
## hand points (hold A to hold, move while holding to drag). The d-pad jumps
## the hand to the next tap target in that direction (stones, shields,
## menu buttons, the Roll box); the left stick moves it freely; the right
## stick drags the crossing sideways. A short press of Start opens and closes
## the in-game menu, B (or Luna's Back key) closes it. Select, Guide and the
## stick clicks do nothing, so a launcher can use holds of them (MAXX:
## Select+Start, both sticks or Guide held for 1 s closes the game). Touch
## or the mouse hides the hand again.
##
## Targets come from the screens without asking them to change: every
## active choice widget's rects (and its Go button once a stone is picked),
## plus any node with a pad_targets() method, a targets() method, or a
## targets / buttons array of {rect} entries. A node whose pad_modal()
## returns true (the open in-game menu) hides every other target. A node in
## the pad_focus group may name one spot with pad_focus(); the hand jumps
## there when it appears (the Roll box).
extends CanvasLayer

const ChoiceWidget := preload("res://game/ui/choice_widget.gd")

## Marks the events this script makes, so it never reacts to its own taps.
const DEVICE := 4242
## The finger index the made-up touches use (real fingers start at 0).
const FINGER := 9
const STICK_DEAD := 0.22
## Viewport units a second at full stick (and while a d-pad is held with
## nothing to jump to).
const SPEED := 820.0
const DRAG_SPEED := 900.0
const REPEAT_FIRST := 0.38
const REPEAT_NEXT := 0.16
## Start opens the menu on a press shorter than this (longer holds are left
## to the launcher).
const START_TAP_MS := 600
## GameSir pads (USB vendor 0x3537) in Xbox mode use the xpad layout.
const GAMESIR_VENDOR := 0x3537
const XPAD_LAYOUT := ",GameSir (Xbox layout),a:b0,b:b1,x:b2,y:b3,back:b6,guide:b8,start:b7,leftstick:b9,rightstick:b10,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpdown:h0.4,dpleft:h0.8,dpright:h0.2,leftx:a0,lefty:a1,lefttrigger:a2,rightx:a3,righty:a4,righttrigger:a5,platform:Linux"
const INK := Color(0.07, 0.04, 0.08)
const FILL := Color(1.0, 0.93, 0.55)

var pos := Vector2(480, 300)
var shown := false
var holding := false
var _hand: Node2D
var _dir := Vector2.ZERO        # the d-pad direction held, or zero
var _start_at := -1             # when Start went down, -1 when up
var _start_alone := false       # no other button pressed while Start is down
var _axes := {}                 # stick axis -> its last value, from any pad
var _repeat := 0.0
## What each active choice widget looked like last frame, to notice a new
## set of targets or a new pick (then the hand goes to it or to Go).
var _seen := {}


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hand = Node2D.new()
	_hand.visible = false
	_hand.draw.connect(_draw_hand)
	add_child(_hand)
	pos = get_viewport().get_visible_rect().get_center()
	Input.joy_connection_changed.connect(_on_pad)
	for id in Input.get_connected_joypads():
		_on_pad(id, true)


## A pad comes or goes: write it down (user://pads.log, for checking a
## launcher like MAXX), and give a GameSir in Xbox mode that SDL does not
## know the standard Xbox 360 layout (the kernel's xpad driver).
func _on_pad(id: int, connected: bool) -> void:
	_axes.clear()
	var info := Input.get_joy_info(id) if connected else {}
	var known := Input.is_joy_known(id) if connected else false
	if connected and not known and int(info.get("vendor_id", 0)) == GAMESIR_VENDOR:
		Input.add_joy_mapping(Input.get_joy_guid(id) + XPAD_LAYOUT, true)
		known = Input.is_joy_known(id)
	var f := FileAccess.open("user://pads.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://pads.log") else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%s pad %d %s: %s guid=%s known=%s info=%s" % [Time.get_datetime_string_from_system(), id,
				"on" if connected else "off", Input.get_joy_name(id) if connected else "",
				Input.get_joy_guid(id) if connected else "", known, info])
		f.close()


# --- input -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event.device == DEVICE:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_set_shown(false)
		return
	if event is InputEventMouseMotion:
		if event.relative.length() > 2.0:
			_set_shown(false)
		return
	if event is InputEventJoypadMotion:
		_axes[event.axis] = event.axis_value
		if absf(event.axis_value) > 0.5:
			_set_shown(true)
		return
	# Luna's controller sends its Back button as a key
	var key := event as InputEventKey
	if key != null and key.keycode == KEY_BACK:
		if key.pressed and not key.echo:
			_set_shown(true)
			get_tree().call_group(&"pad_menu", "pad_back")
		return
	var jb := event as InputEventJoypadButton
	if jb == null:
		return
	if jb.pressed:
		_set_shown(true)
		if jb.button_index != JOY_BUTTON_START:
			_start_alone = false
	match jb.button_index:
		JOY_BUTTON_A:
			if jb.pressed and not holding:
				holding = true
				_mouse_button(true)
			elif not jb.pressed and holding:
				holding = false
				_mouse_button(false)
				_follow_go.call_deferred()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var d := _dpad_vec(jb.button_index)
			if jb.pressed:
				_dir = d
				_repeat = REPEAT_FIRST
				_step(d)
			elif _dir == d:
				_dir = Vector2.ZERO
		JOY_BUTTON_START:
			# on letting go, and only a short press of Start alone: a launcher
			# (MAXX) uses Select+Start held for its own close
			if jb.pressed:
				_start_at = Time.get_ticks_msec()
				_start_alone = not Input.is_joy_button_pressed(jb.device, JOY_BUTTON_BACK)
			elif _start_at >= 0:
				if _start_alone and Time.get_ticks_msec() - _start_at < START_TAP_MS:
					get_tree().call_group(&"pad_menu", "pad_toggle")
				_start_at = -1
		JOY_BUTTON_B:
			if jb.pressed:
				get_tree().call_group(&"pad_menu", "pad_back")


func _process(delta: float) -> void:
	var vis := get_viewport().get_visible_rect()
	# the left stick moves the hand freely
	var stick := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	if stick.length() > STICK_DEAD:
		var k := (stick.length() - STICK_DEAD) / (1.0 - STICK_DEAD)
		_move_to(pos + stick.normalized() * k * k * SPEED * _real(delta))
	# the right stick drags sideways (the crossing scrolls to far stones)
	var rx := _axis(JOY_AXIS_RIGHT_X)
	if absf(rx) > STICK_DEAD:
		_drag(Vector2(-signf(rx) * (absf(rx) - STICK_DEAD) * DRAG_SPEED * _real(delta), 0))
	# a held d-pad repeats its jump, or glides when there is nothing to jump to
	if _dir != Vector2.ZERO:
		if _targets().is_empty():
			_move_to(pos + _dir * SPEED * 0.55 * _real(delta))
		else:
			_repeat -= _real(delta)
			if _repeat <= 0.0:
				_repeat = REPEAT_NEXT
				_step(_dir)
	if shown and not holding:
		_watch_choices()
	pos = pos.clamp(vis.position, vis.end - Vector2.ONE)
	_hand.position = pos.round()


## The menu stops time (Engine.time_scale 0), so motion uses real time.
func _real(delta: float) -> float:
	return delta / Engine.time_scale if Engine.time_scale > 0.0 else 1.0 / 60.0


func _axis(a: int) -> float:
	return float(_axes.get(a, 0.0))


func _dpad_vec(b: int) -> Vector2:
	match b:
		JOY_BUTTON_DPAD_LEFT:
			return Vector2.LEFT
		JOY_BUTTON_DPAD_RIGHT:
			return Vector2.RIGHT
		JOY_BUTTON_DPAD_UP:
			return Vector2.UP
	return Vector2.DOWN


func _set_shown(on: bool) -> void:
	if shown == on:
		return
	shown = on
	_hand.visible = on
	if not on and holding:
		holding = false
		_mouse_button(false)
	if on:
		_seen.clear()


# --- the d-pad jump ------------------------------------------------------------

## Jumps the hand to the nearest target roughly in direction d (the same
## scoring the choice widget uses), or nudges it when there is none.
func _step(d: Vector2) -> void:
	var best := Rect2()
	var best_score := INF
	for r: Rect2 in _targets():
		var c := r.get_center()
		if r.has_point(pos):
			continue
		var delta := c - pos
		var along := delta.normalized().dot(d)
		if along < 0.3:
			continue
		var score := delta.length() / along
		if score < best_score:
			best_score = score
			best = r
	if best_score < INF:
		_move_to(best.get_center())
	elif _targets().is_empty():
		_move_to(pos + d * 48.0)


## Every tap target on screen now, in viewport coordinates.
func _targets() -> Array:
	var out := []
	var modal := []
	_walk(get_tree().root, out, modal)
	var vis := get_viewport().get_visible_rect()
	var list: Array = modal if not modal.is_empty() else out
	return list.filter(func(r: Rect2): return vis.has_point(r.get_center()))


func _walk(n: Node, out: Array, modal: Array) -> void:
	if n == self:
		return
	if n is CanvasItem and not n.is_visible_in_tree():
		return
	if n is CanvasLayer and not n.visible:
		return
	if n is CanvasItem:
		var found := _targets_of(n)
		if not found.is_empty():
			var xf: Transform2D = n.get_global_transform_with_canvas()
			var dest := modal if n.has_method("pad_modal") and n.pad_modal() else out
			for r: Rect2 in found:
				dest.append(xf * r)
	for c in n.get_children():
		_walk(c, out, modal)


func _targets_of(n: CanvasItem) -> Array:
	var raw = null
	if n is ChoiceWidget:
		var w: ChoiceWidget = n
		if not w.active:
			return []
		raw = w.rects.duplicate()
		if w.confirm and w.chosen >= 0:
			raw.append(w.go_rect())
	elif n.has_method("pad_targets"):
		raw = n.pad_targets()
	elif n.has_method("targets"):
		raw = n.targets()
	elif "targets" in n and n.get("targets") is Array:
		raw = n.get("targets")
	elif "buttons" in n and n.get("buttons") is Array:
		raw = n.get("buttons")
	if not (raw is Array):
		return []
	var rects := []
	for t in raw:
		if t is Rect2:
			rects.append(t)
		elif t is Dictionary and t.get("rect") is Rect2:
			rects.append(t["rect"])
	return rects.filter(func(r: Rect2): return r.has_area())


## A new set of choices puts the hand on the one the screen starts on; a
## stone picked with Go showing puts it on Go.
func _watch_choices() -> void:
	var now := {}
	for w in get_tree().get_nodes_in_group(ChoiceWidget.PAD_GROUP):
		var cw := w as ChoiceWidget
		if cw == null or not cw.active or not cw.is_visible_in_tree() or cw.rects.is_empty():
			continue
		var key := cw.get_instance_id()
		var sig := str(cw.rects)
		now[key] = sig
		if _seen.get(key, "") != sig:
			var start: Rect2 = cw.rects[clampi(cw.highlight, 0, cw.rects.size() - 1)]
			_move_to(cw.get_global_transform_with_canvas() * start.get_center())
	# screens in the pad_focus group name one spot (the Roll box) to go to
	for n in get_tree().get_nodes_in_group(&"pad_focus"):
		var ci := n as CanvasItem
		if ci == null or not ci.is_visible_in_tree() or not ci.has_method("pad_focus"):
			continue
		var r: Rect2 = ci.pad_focus()
		if not r.has_area():
			continue
		var key := ci.get_instance_id()
		now[key] = str(r)
		if _seen.get(key, "") != now[key]:
			_move_to(ci.get_global_transform_with_canvas() * r.get_center())
	_seen = now


func _follow_go() -> void:
	for w in get_tree().get_nodes_in_group(ChoiceWidget.PAD_GROUP):
		var cw := w as ChoiceWidget
		if cw != null and cw.active and cw.confirm and cw.chosen >= 0 and cw.is_visible_in_tree():
			_move_to(cw.get_global_transform_with_canvas() * cw.go_rect().get_center())
			return


func _move_to(p: Vector2) -> void:
	var vis := get_viewport().get_visible_rect()
	p = p.clamp(vis.position, vis.end - Vector2.ONE)
	if p == pos:
		return
	var rel := p - pos
	pos = p
	if holding:
		_drag(rel, false)


# --- made-up taps --------------------------------------------------------------
# They go in as one finger on the screen, as on the tablet: every screen reads
# touch the same as the mouse (game/ui/pointer.gd), and touch skips GUI
# controls that would swallow a mouse click.

func _mouse_button(down: bool) -> void:
	_hand.queue_redraw()
	var e := InputEventScreenTouch.new()
	e.device = DEVICE
	e.index = FINGER
	e.pressed = down
	e.position = pos
	_send(e)


## A finger sliding. With the A button up (the right stick) it slides
## without a press first: the crossing scrolls, and screens that wait for a
## press ignore it.
func _drag(rel: Vector2, move_hand := false) -> void:
	if move_hand:
		pos += rel
	var e := InputEventScreenDrag.new()
	e.device = DEVICE
	e.index = FINGER
	e.position = pos
	e.relative = rel
	e.screen_relative = rel
	_send(e)


## Straight into the game's viewport, in its own coordinates (the hand's), so
## no window scaling can move the spot.
func _send(e: InputEvent) -> void:
	get_viewport().push_input(e, true)


# --- the hand ----------------------------------------------------------------

## A chunky pointing arrow, its tip on the spot it taps; it dips while A is held.
func _draw_hand() -> void:
	var s := 1.6 if not holding else 1.4
	var pts := PackedVector2Array([
		Vector2(0, 0), Vector2(0, 22), Vector2(6, 17), Vector2(10, 27),
		Vector2(15, 25), Vector2(11, 16), Vector2(18, 16)])
	var big := PackedVector2Array()
	for p in pts:
		big.append(p * s)
	var outline := PackedVector2Array()
	var c := Vector2(7, 14) * s
	for p in big:
		outline.append(c + (p - c) * 1.28)
	_hand.draw_colored_polygon(outline, INK)
	_hand.draw_colored_polygon(big, FILL if not holding else FILL.darkened(0.2))
