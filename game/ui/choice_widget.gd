## The shared choice widget (plan section 12): big targets, one highlighted.
## Touch or mouse picks on a fresh press inside a target; the arrow keys
## move the highlight and Space or Enter picks (a gamepad taps through
## game/pad_cursor.gd instead). Nothing picks for 300 ms after present().
## The owner draws the targets; this draws only the highlight.
## With confirm on, picking takes two taps: a tap selects a target (the
## highlight shows on it) and a Go button appears above it; tapping Go picks.
## Tapping another target moves the selection.
extends Node2D

signal picked(index: int)
signal selected(index: int)

const InputGate := preload("res://logic/core/input_gate.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const WorldFrame := preload("res://game/ui/world_frame.gd")

const PAD := 6.0
## The controller cursor (game/pad_cursor.gd) finds the widgets in this group.
const PAD_GROUP := &"pad_choice"
const GO_SIZE := Vector2(150, 84)
const GO_FONT := 48
const GO_GREEN := Color(0.2, 0.62, 0.3)
const INK := Color(0.96, 0.94, 0.9)
const DARK := Color(0.07, 0.04, 0.08)

## false hides the highlight frame (removed). The d-pad still moves it.
var show_highlight := false
## true: select first, then tap Go (stones on the crossing; Terrence
## 2026-11-05). The highlight shows only on the selected target.
var confirm := false
## The green button's word and size ("Go" on the crossing, "Select" in fights).
var go_label := "Go"
var go_size := GO_SIZE
## Where the Go button's middle sits, from the selected target's middle.
var go_offset := Vector2(0, -175)
## The Go button is kept inside this (local coordinates); empty for no limit.
var go_area := Rect2()
## The world whose nine-slice frame the Go button wears (the same frames as
## the talk box and the name boxes). Empty, or a world with no frame, keeps
## the old green button.
var world_id := ""
var rects: Array = []
var highlight := 0
var chosen := -1  # the selected target in confirm mode, -1 before a tap
var active := false
## false while a name is being typed: its letters, Space and Enter belong to
## the text box, not to the buttons.
var keys_on := true
var gate := InputGate.new()


func _enter_tree() -> void:
	add_to_group(PAD_GROUP)


func present(target_rects: Array, start := 0) -> void:
	rects = target_rects
	highlight = clampi(start, 0, rects.size() - 1)
	chosen = -1
	active = true
	gate.present(Time.get_ticks_msec())
	queue_redraw()


func close() -> void:
	active = false
	rects = []
	chosen = -1
	gate.close()
	queue_redraw()


func _process(_delta: float) -> void:
	if not active or not keys_on:
		return
	for dir in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_just_pressed(dir):
			_move(_dir_vec(dir))
			if confirm:
				_select(highlight)
	if Input.is_action_just_pressed("pick") and gate.accepts(Time.get_ticks_msec()):
		if confirm and chosen != highlight:
			_select(highlight)
		else:
			_pick(highlight)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if not Pointer.is_press(event):
		return
	var pos := Pointer.local_pos(self, event)
	if confirm and chosen >= 0 and go_rect().grow(PAD).has_point(pos):
		get_viewport().set_input_as_handled()
		if gate.accepts(Time.get_ticks_msec()):
			_pick(chosen)
		return
	for i in rects.size():
		if _rect(i).grow(PAD).has_point(pos):
			get_viewport().set_input_as_handled()
			if gate.accepts(Time.get_ticks_msec()):
				highlight = i
				if confirm:
					_select(i)
				else:
					_pick(i)
			return


## The Go button, above the selected target (confirm mode only).
func go_rect() -> Rect2:
	if chosen < 0:
		return Rect2()
	var r := Rect2(_rect(chosen).get_center() + go_offset - go_size / 2.0, go_size)
	if go_area.has_area():
		r.position.x = clampf(r.position.x, go_area.position.x, go_area.end.x - r.size.x)
	return r


func _select(i: int) -> void:
	var changed := i != chosen
	chosen = i
	highlight = i
	queue_redraw()
	if changed:
		selected.emit(i)


func _pick(i: int) -> void:
	active = false
	gate.close()
	queue_redraw()
	picked.emit(i)


## Spatial navigation: the nearest target roughly in the pressed direction.
func _move(d: Vector2) -> void:
	if rects.is_empty():
		return
	var here: Vector2 = _rect(highlight).get_center()
	var best := -1
	var best_score := INF
	for i in rects.size():
		if i == highlight:
			continue
		var delta: Vector2 = _rect(i).get_center() - here
		var along := delta.normalized().dot(d)
		if along < 0.3:
			continue
		var score := delta.length() / along
		if score < best_score:
			best_score = score
			best = i
	if best >= 0:
		highlight = best


func _dir_vec(action: String) -> Vector2:
	match action:
		"move_left":
			return Vector2.LEFT
		"move_right":
			return Vector2.RIGHT
		"move_up":
			return Vector2.UP
	return Vector2.DOWN


func _draw() -> void:
	if not active or rects.is_empty():
		return
	if confirm and chosen >= 0:
		_draw_go()


## A big Go button with a little point down toward the selection. It wears
## the world's frame and holds still (Terrence 2026-12-22: no breathing).
func _draw_go() -> void:
	var r := go_rect()
	var tip := _rect(chosen).get_center() + Vector2(0, -_rect(chosen).size.y / 2.0 - 10.0)
	var b := clampf(tip.x, r.position.x + 30.0, r.end.x - 30.0)
	var framed := WorldFrame.has_frame(world_id)
	# the point starts below the frame's bottom trim on a framed button
	var top := r.end.y + (WorldFrame.overhang(world_id) - 2.0 if framed else -2.0)
	var tail := PackedVector2Array([Vector2(b - 22, top), Vector2(b + 22, top), Vector2(b, maxf(minf(tip.y, r.end.y + 26), top + 14.0))])
	if framed:
		draw_colored_polygon(tail, DARK)
		var inner := PackedVector2Array([Vector2(b - 14, top - 1), Vector2(b + 14, top - 1), Vector2(b, tail[2].y - 7)])
		draw_colored_polygon(inner, INK)
		WorldFrame.draw(self, r, world_id)
	else:
		draw_colored_polygon(tail, GO_GREEN)
		RoundBox.fill(self, r.grow(2), DARK, 20.0)
		RoundBox.fill(self, r, GO_GREEN, 18.0)
	var font := ThemeDB.fallback_font
	var at := Vector2(r.position.x, r.get_center().y + GO_FONT * 0.36)
	draw_string_outline(font, at, go_label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, GO_FONT, 8, DARK)
	draw_string(font, at, go_label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, GO_FONT, INK)


func _rect(i: int) -> Rect2:
	return rects[i]
