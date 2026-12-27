## Controller play for PC (Windows and Linux), on top of touch and mouse.
## A hand cursor shows while a gamepad is in use. Every screen already takes
## taps, so the cursor taps for the child: A presses and lets go where the
## hand points (hold A to hold, move while holding to drag). The d-pad jumps
## the hand to the next tap target in that direction (stones, shields,
## menu buttons, the Roll box, the next dot on a die); the left stick moves it
## freely and lets it settle on the nearest target when let go; the right
## stick drags the crossing sideways. Tapping a dot moves the hand on to the
## next one, so A, A, A counts a roll. A short press of Start opens and closes
## the in-game menu; B (or Luna's Back key) closes it, and elsewhere taps the
## screen's own Back button. L1 and R1 turn tabs. Select, Guide and the
## stick clicks do nothing, so a launcher can use holds of them (MAXX:
## Select+Start, both sticks or Guide held for 1 s closes the game). Touch
## or the mouse hides the hand again.
##
## Targets come from the screens without asking them to change: every
## active choice widget's rects (and its Go button once a stone is picked),
## plus any node with a pad_targets() method, a targets() method, or a
## targets / buttons array of {rect} entries. A node in the pad_modal group
## whose pad_modal() returns true (the open in-game menu) hides every other
## target. A node in the pad_focus group may name one spot with pad_focus();
## the hand jumps there when it appears (the Roll box). Optional, on any
## visible node: pad_back_rect() (what B taps), pad_x_rect() (what X taps),
## pad_shoulder(step) (what L1 and R1 tap) and pad_reveal(rect) (scroll a far
## target into view).
extends CanvasLayer

const ChoiceWidget := preload("res://game/ui/choice_widget.gd")
const DieView := preload("res://game/ui/die_view.gd")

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
## Letting go of the left stick settles the hand on a target this near.
const SETTLE := 84.0
## A target cut by the screen's edge counts while this much of it shows.
const EDGE_SHOWS := 24.0
## The mouse pointer comes back after this many small moves in a row. A
## finger on a Steam Deck arrives as one jump of the mouse and a click, and
## should not leave an arrow on the game.
const MOUSE_MOVES := 4
const MOUSE_GAP_MS := 300
## The "A" beside the hand goes once A has been pressed this often, and comes
## back when nobody has pressed anything for a while.
const LEARNED_A := 6
const IDLE_BADGE_S := 8.0
## Start opens the menu on a press shorter than this (longer holds are left
## to the launcher).
const START_TAP_MS := 600
## The same button from two pads this close together is one press: with Steam
## Input a game can see both the real pad and the one Steam makes from it.
const ECHO_MS := 40
## GameSir pads (USB vendor 0x3537) in Xbox mode use the xpad layout.
const GAMESIR_VENDOR := 0x3537
const XPAD_LAYOUT := ",GameSir (Xbox layout),a:b0,b:b1,x:b2,y:b3,back:b6,guide:b8,start:b7,leftstick:b9,rightstick:b10,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpdown:h0.4,dpleft:h0.8,dpright:h0.2,leftx:a0,lefty:a1,lefttrigger:a2,rightx:a3,righty:a4,righttrigger:a5,platform:Linux"
const INK := Color(0.07, 0.04, 0.08)
const FILL := Color(1.0, 0.93, 0.55)
const BADGE_INK := Color(0.96, 0.94, 0.9)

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
var _focused := {}              # which of those came from the pad_focus group
var _tapped: Node = null        # whose target the A press landed on
var _gliding := false           # the left stick is moving the hand
var _modal_id := 0              # the open menu the hand is in, 0 for none
var _before_modal := Vector2.ZERO
var _presses := 0
var _idle := 0.0
var _mouse_moves := 0
var _mouse_at := 0
var _last: InputEventJoypadButton = null
var _last_at := 0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hand = Node2D.new()
	_hand.visible = false
	_hand.draw.connect(_draw_hand)
	add_child(_hand)
	pos = get_viewport().get_visible_rect().get_center()
	_show_pointer(false)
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
			_mouse_moved(event)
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
			_back()
		return
	var jb := event as InputEventJoypadButton
	if jb == null or _is_echo(jb):
		return
	var woke := jb.pressed and not shown
	if jb.pressed:
		_idle = 0.0
		_set_shown(true)
		if jb.button_index != JOY_BUTTON_START:
			_start_alone = false
	match jb.button_index:
		JOY_BUTTON_A:
			if jb.pressed and woke:
				# the first press only brings the hand out: it can't tap a
				# spot nobody has seen it point at
				_go_home()
			elif jb.pressed and not holding:
				_presses += 1
				holding = true
				_tapped = _node_at(pos)
				_mouse_button(true)
			elif not jb.pressed and holding:
				holding = false
				_mouse_button(false)
				_after_tap.call_deferred()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var d := _dpad_vec(jb.button_index)
			if jb.pressed:
				_dir = d
				_repeat = REPEAT_FIRST
				if woke:
					_go_home()
				else:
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
			if jb.pressed and not holding:
				_back()
		JOY_BUTTON_X:
			if jb.pressed and not holding:
				_tap_named(&"pad_x_rect", [])
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if jb.pressed and not holding:
				_shoulder(1 if jb.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
		JOY_BUTTON_Y:
			# a crossing and a fight say their own question again ("repeat");
			# a menu screen says its prompt
			if jb.pressed and get_tree().get_first_node_in_group(&"pad_repeat") == null:
				Ellwynn.replay_prompt()


func _is_echo(jb: InputEventJoypadButton) -> bool:
	var now := Time.get_ticks_msec()
	if _last != null and jb.device != _last.device and jb.button_index == _last.button_index \
			and jb.pressed == _last.pressed and now - _last_at < ECHO_MS:
		return true
	_last = jb
	_last_at = now
	return false


func _process(delta: float) -> void:
	var vis := get_viewport().get_visible_rect()
	# the left stick moves the hand freely; let go, it settles on a target
	var stick := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	if stick.length() > STICK_DEAD:
		var k := (stick.length() - STICK_DEAD) / (1.0 - STICK_DEAD)
		_move_to(pos + stick.normalized() * k * k * SPEED * _real(delta))
		_gliding = true
		_idle = 0.0
	elif _gliding:
		_gliding = false
		if shown and not holding:
			_settle()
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
	var badge := _badge()
	_idle += _real(delta)
	if badge != _badge():
		_hand.queue_redraw()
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
	if on:
		_show_pointer(false)
	if not on and holding:
		holding = false
		_mouse_button(false)
	if on:
		_seen.clear()
		_modal_id = 0


## True while the hand needs every frame (game/frame_pacing.gd).
func moving() -> bool:
	return shown and (_gliding or holding or _dir != Vector2.ZERO or absf(_axis(JOY_AXIS_RIGHT_X)) > STICK_DEAD)


# --- the mouse pointer ------------------------------------------------------------

## A mouse or a trackpad in use shows its pointer again; a finger that Steam
## sends as a mouse (a jump and a click, or a drag) does not.
func _mouse_moved(e: InputEventMouseMotion) -> void:
	var now := Time.get_ticks_msec()
	if e.button_mask != 0 or now - _mouse_at > MOUSE_GAP_MS:
		_mouse_moves = 0
	_mouse_at = now
	_mouse_moves += 1
	if _mouse_moves >= MOUSE_MOVES:
		_show_pointer(true)


func _show_pointer(on: bool) -> void:
	if not OS.has_feature("pc") or DisplayServer.get_name() == "headless":
		return
	var want := Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != want:
		Input.mouse_mode = want


# --- the d-pad jump ------------------------------------------------------------

## Jumps the hand to the nearest target roughly in direction d (the same
## scoring the choice widget uses), or nudges it when there is none. A target
## past the screen's edge (a far stone) is scrolled into view first.
func _step(d: Vector2) -> void:
	var all := _found()
	var near := _nearest(all.filter(func(t): return t["shows"]), d)
	if near.is_empty():
		var far := _nearest(all.filter(func(t): return not t["shows"]), d)
		if not far.is_empty() and _reveal(far):
			return
		if all.is_empty():
			_move_to(pos + d * 48.0)
		return
	_move_to(_spot(near["rect"]))


func _nearest(list: Array, d: Vector2) -> Dictionary:
	var best := {}
	var best_score := INF
	var from := _from(list)
	for t: Dictionary in list:
		var r: Rect2 = t["rect"]
		if r.has_point(pos):
			continue
		var delta := r.get_center() - from
		var along := delta.normalized().dot(d)
		if along < 0.3:
			continue
		var score := delta.length() / along
		if score < best_score:
			best_score = score
			best = t
	return best


## Where a jump starts: the middle of the target the hand is on (the smallest
## one there; "tap anywhere" does not count), else the hand itself.
func _from(list: Array) -> Vector2:
	var out := pos
	var area := get_viewport().get_visible_rect().get_area() * 0.9
	for t: Dictionary in list:
		var r: Rect2 = t["rect"]
		if r.has_point(pos) and r.get_area() < area:
			area = r.get_area()
			out = r.get_center()
	return out


## Where the hand rests on a target: low and to the right of its middle, so
## the number on a stone or a shield stays in sight above the hand. A dot on
## a die is too small for that, and gets the tip.
static func _spot(r: Rect2) -> Vector2:
	if minf(r.size.x, r.size.y) < 40.0:
		return r.get_center()
	return r.get_center() + Vector2(minf(r.size.x * 0.2, 36.0), minf(r.size.y * 0.27, 30.0))


## Asks the screen that owns an off-screen target to scroll to it, and puts
## the hand there.
func _reveal(t: Dictionary) -> bool:
	var n: Node = t["node"]
	while n != null and not n.has_method("pad_reveal"):
		n = n.get_parent()
	if n == null:
		return false
	var xf: Transform2D = (n as CanvasItem).get_global_transform_with_canvas()
	var shift: Vector2 = n.pad_reveal(xf.affine_inverse() * (t["rect"] as Rect2))
	if shift == Vector2.ZERO:
		return false
	_move_to(_spot(t["rect"]) + xf.basis_xform(shift))
	return true


## Lets go of the stick near a target: the hand settles on it.
func _settle() -> void:
	var best := Vector2.INF
	var spot := Vector2.ZERO
	for t: Dictionary in _found():
		if not t["shows"]:
			continue
		var r: Rect2 = t["rect"]
		if r.has_point(pos):
			return  # already on one: stay on the spot the child chose
		var c := r.get_center()
		var edge := pos.clamp(r.position, r.end)
		if edge.distance_to(pos) <= SETTLE and c.distance_to(pos) < best.distance_to(pos):
			best = c
			spot = _spot(r)
	if best != Vector2.INF:
		_move_to(spot)


## Every tap target on screen now, in viewport coordinates.
func _targets() -> Array:
	return _found().filter(func(t): return t["shows"]).map(func(t): return t["rect"])


## Every target of the screen (or of the open menu, when there is one):
## [{rect, node, shows}]. rect is cut to the screen when part of it shows, so
## the hand stays on the part a finger could reach.
func _found() -> Array:
	var out := []
	var top := _modal()
	if top != null:
		_add(top, out)
	else:
		_walk(get_tree().root, out)
	return out


## The open menu, picker or question that takes every tap, or null.
func _modal() -> CanvasItem:
	for n in get_tree().get_nodes_in_group(&"pad_modal"):
		var ci := n as CanvasItem
		if ci != null and ci.is_visible_in_tree() and ci.pad_modal():
			return ci
	return null


func _walk(n: Node, out: Array) -> void:
	if n == self:
		return
	if n is CanvasItem and not n.is_visible_in_tree():
		return
	if n is CanvasLayer and not n.visible:
		return
	if n is CanvasItem or n is CanvasLayer:
		_add(n, out)
	for c in n.get_children():
		_walk(c, out)


## A node's own space to the screen's.
func _xf(n: Node) -> Transform2D:
	return n.get_global_transform_with_canvas() if n is CanvasItem else (n as CanvasLayer).get_final_transform()


func _add(n: Node, out: Array) -> void:
	var rects := _targets_of(n)
	if rects.is_empty():
		return
	var vis := get_viewport().get_visible_rect()
	var xf := _xf(n)
	for r: Rect2 in rects:
		var at := xf * r
		if at.size.x >= vis.size.x and at.size.y >= vis.size.y:
			at = vis  # "tap anywhere": its middle is the middle of the screen
		var cut := at.intersection(vis)
		var shows := cut.size.x >= minf(EDGE_SHOWS, at.size.x) and cut.size.y >= minf(EDGE_SHOWS, at.size.y)
		out.append({"rect": cut if shows else at, "node": n, "shows": shows})


## Whose target the point p is on (the smallest one there), or null.
func _node_at(p: Vector2) -> Node:
	var best: Node = null
	var area := INF
	for t: Dictionary in _found():
		var r: Rect2 = t["rect"]
		if t["shows"] and r.has_point(p) and r.get_area() < area:
			area = r.get_area()
			best = t["node"]
	return best


func _targets_of(n: Node) -> Array:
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
## stone picked with Go showing puts it on Go. An open menu takes the hand
## and gives it back where it was.
func _watch_choices() -> void:
	var top := _modal()
	if top != null:
		if _modal_id == 0:
			_before_modal = pos
		if _modal_id != top.get_instance_id():
			_modal_id = top.get_instance_id()
			_move_to(_modal_start(top))
		return
	if _modal_id != 0:
		_modal_id = 0
		_move_to(_before_modal)
	var now := {}
	for w in get_tree().get_nodes_in_group(ChoiceWidget.PAD_GROUP):
		var cw := w as ChoiceWidget
		if cw == null or not cw.active or not cw.is_visible_in_tree() or cw.rects.is_empty():
			continue
		var key := cw.get_instance_id()
		var sig := _shape(cw.rects)
		now[key] = sig
		if _seen.get(key, "") != sig:
			_move_to(_start_of(cw))
	var focused := {}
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
		focused[key] = true
		if _seen.get(key, "") != now[key]:
			_move_to(_middle(ci, r))
	# the letters were put away: back to where the screen itself starts
	for key in _seen:
		if _focused.has(key) and not now.has(key) and not on_target(pos):
			_go_start()
			break
	_focused = focused
	_seen = now


## The widget's rects measured from the first one: the same stones scrolled
## sideways are not a new set of choices.
func _shape(rects: Array) -> String:
	var from: Vector2 = rects[0].position
	var out := PackedStringArray()
	for r: Rect2 in rects:
		out.append("%d,%d,%d,%d" % [roundi(r.position.x - from.x), roundi(r.position.y - from.y), roundi(r.size.x), roundi(r.size.y)])
	return ";".join(out)


func _start_of(cw: ChoiceWidget) -> Vector2:
	var r: Rect2 = cw.rects[clampi(cw.highlight, 0, cw.rects.size() - 1)]
	if cw.confirm and cw.chosen >= 0:
		r = cw.go_rect()
	return _middle(cw, r)


func _modal_start(top: CanvasItem) -> Vector2:
	var r := Rect2()
	if top.has_method("pad_focus"):
		r = top.pad_focus()
	if not r.has_area():
		var rects := _targets_of(top)
		if rects.is_empty():
			return pos
		r = rects[0]
	return _middle(top, r)


## On the first choices up now, wherever the screen starts them.
func _go_start() -> void:
	for w in get_tree().get_nodes_in_group(ChoiceWidget.PAD_GROUP):
		var cw := w as ChoiceWidget
		if cw != null and cw.active and cw.is_visible_in_tree() and not cw.rects.is_empty():
			_move_to(_start_of(cw))
			return


## A target shows under the point p.
func on_target(p: Vector2) -> bool:
	return _node_at(p) != null


## The resting spot on the part of r (in n's space) that shows on the screen.
func _middle(n: CanvasItem, r: Rect2) -> Vector2:
	var at: Rect2 = n.get_global_transform_with_canvas() * r
	var cut := at.intersection(get_viewport().get_visible_rect())
	return _spot(cut if cut.has_area() else at)


## Puts the hand where the screen starts: the open menu, the choices up now,
## or the spot the screen names.
func _go_home() -> void:
	_seen.clear()
	_modal_id = 0
	_watch_choices()


## After A lets go: on to the next dot to count, or to Go once a stone is
## picked.
func _after_tap() -> void:
	var from := _tapped
	_tapped = null
	if not shown:
		return
	if is_instance_valid(from) and from is DieView and from.visible:
		_next_dot(from)
		return
	for w in get_tree().get_nodes_in_group(ChoiceWidget.PAD_GROUP):
		var cw := w as ChoiceWidget
		if cw != null and cw.active and cw.confirm and cw.chosen >= 0 and cw.is_visible_in_tree():
			_move_to(_middle(cw, cw.go_rect()))
			return


## The next dot on this die, else on the next die to its right (then from the
## left again), else back to the choices: every dot has been counted.
func _next_dot(from: DieView) -> void:
	var left := []
	for t: Dictionary in _found():
		if t["node"] is DieView and t["shows"] and t["node"].countable:
			if t["node"] == from:
				_move_to(t["rect"].get_center())
				return
			left.append(t)
	if from.cover != "":
		return  # it only peeked at its dots
	left.sort_custom(func(a, b): return a["rect"].position.x < b["rect"].position.x)
	for t: Dictionary in left:
		if t["rect"].position.x > pos.x:
			_move_to(t["rect"].get_center())
			return
	if not left.is_empty():
		_move_to(left[0]["rect"].get_center())
		return
	_go_home()


# --- B, L1 and R1 -------------------------------------------------------------------

## B: out of the open menu, else a tap on the screen's own Back button. In a
## crossing or a fight there is none, and B does nothing.
func _back() -> void:
	for n in get_tree().get_nodes_in_group(&"pad_menu"):
		if n.pad_back():
			return
	_tap_named(&"pad_back_rect", [])


func _shoulder(step: int) -> void:
	_tap_named(&"pad_shoulder", [step])


## Taps the spot the open menu, or else the first screen that has the method,
## names (an empty rect: nothing to tap).
func _tap_named(method: StringName, args: Array) -> void:
	var top := _modal()
	var n: Node = top if top != null else _with_method(get_tree().root, method)
	if n == null or not n.has_method(method):
		return
	var r: Rect2 = n.callv(method, args)
	if not r.has_area():
		return
	_move_to(_middle(n as CanvasItem, r))
	_tapped = null
	_mouse_button(true)
	_mouse_button(false)


func _with_method(n: Node, method: StringName) -> Node:
	if n == self or (n is CanvasItem and not n.is_visible_in_tree()) or (n is CanvasLayer and not n.visible):
		return null
	if n is CanvasItem and n.has_method(method) and (n.callv(method, [0] if method == &"pad_shoulder" else []) as Rect2).has_area():
		return n
	for c in n.get_children():
		var got := _with_method(c, method)
		if got != null:
			return got
	return null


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
	if _badge():
		# which button: a dark round "A", like the one under the child's thumb
		var at := Vector2(46, 40)
		_hand.draw_circle(at, 17.0, BADGE_INK, true, -1.0, true)
		_hand.draw_circle(at, 14.5, INK, true, -1.0, true)
		_hand.draw_string(ThemeDB.fallback_font, at + Vector2(-14, 8), "A", HORIZONTAL_ALIGNMENT_CENTER, 28, 22, BADGE_INK)


## The "A" shows until the child has the hang of it, and again after a pause.
func _badge() -> bool:
	return _presses < LEARNED_A or _idle > IDLE_BADGE_S
