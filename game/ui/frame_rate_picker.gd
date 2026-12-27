## Shared by the title screen and the in-game menu. The caller stays on its
## own screen and the game remains paused if opened in the middle of a turn.
extends Node2D

signal dismissed

const Pacing := preload("res://game/frame_pacing.gd")
const M3 := preload("res://game/ui/m3.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const PANEL := Rect2(192, 36, 576, 468)
const BACK := Rect2(208, 48, 60, 60)

var pacing: Pacing
var _focus := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"pad_modal")
	pacing.changed.connect(queue_redraw)
	hide()


func open() -> void:
	_focus = -1
	show()
	queue_redraw()


func close() -> void:
	if visible:
		hide()
		dismissed.emit()


func _label(rate: int) -> String:
	match rate:
		Pacing.NATIVE: return "Native"
		Pacing.SAVER: return "Battery saver"
		_: return "%d FPS" % rate


func draw_button(ci: CanvasItem, r: Rect2) -> void:
	RoundBox.button(ci, r, M3.SURFACE_CONTAINER_HIGHEST, 14.0)
	var value := "Saver · 30 FPS" if pacing.system_saver else _label(pacing.preference)
	var text := Rect2(r.position + Vector2(4, 0), Vector2(r.size.x - 28, r.size.y))
	text.position.y -= 13
	M3.text_center(ci, text, "Frame rate", 18, M3.ON_SURFACE)
	text.position.y += 24
	M3.text_center(ci, text, value, 22, M3.PRIMARY)
	var c := Vector2(r.end.x - 23, r.get_center().y)
	ci.draw_colored_polygon([c + Vector2(-9, -4), c + Vector2(9, -4), c + Vector2(0, 6)], M3.PRIMARY)


func option_rect(i: int) -> Rect2:
	return Rect2(216 + (i % 2) * 270, 154 + floori(i / 2.0) * 74, 258, 62)


## The controller's targets (game/pad_cursor.gd), and nothing else while the
## picker is up. The hand starts on the rate in use.
func pad_targets() -> Array:
	var out := [BACK]
	for i in Pacing.OPTIONS.size():
		out.append(option_rect(i))
	return out


func pad_modal() -> bool:
	return visible


func pad_focus() -> Rect2:
	return option_rect(maxi(Pacing.OPTIONS.find(pacing.preference), 0))


func pad_back_rect() -> Rect2:
	return BACK if visible else Rect2()


func _input(event: InputEvent) -> void:
	# a controller taps through its hand cursor, which needs these itself
	if not visible or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return
	get_viewport().set_input_as_handled()
	if Pointer.is_press(event):
		var pos := Pointer.local_pos(self, event)
		if BACK.has_point(pos) or not PANEL.has_point(pos):
			close()
			return
		for i in Pacing.OPTIONS.size():
			if option_rect(i).has_point(pos):
				pacing.select_rate(Pacing.OPTIONS[i])
				close()
				return
	elif event.is_action_pressed("back") or event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("pick"):
		if _focus >= 0:
			pacing.select_rate(Pacing.OPTIONS[_focus])
		close()
	else:
		var step := 0
		if event.is_action_pressed("move_left"): step = -1
		if event.is_action_pressed("move_right"): step = 1
		if event.is_action_pressed("move_up"): step = -2
		if event.is_action_pressed("move_down"): step = 2
		if step != 0:
			var current := _focus if _focus >= 0 else Pacing.OPTIONS.find(pacing.preference)
			_focus = posmod(current + step, Pacing.OPTIONS.size())
			queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-position, get_viewport_rect().size), M3.SCRIM)
	RoundBox.fill(self, PANEL, M3.SURFACE_CONTAINER, 24.0)
	RoundBox.frame(self, PANEL, M3.PRIMARY, 3.0, 24.0)
	M3.icon_button(self, BACK, M3.Icon.BACK, true)
	M3.text_center(self, Rect2(260, 48, 440, 60), "Frame rate", 36, M3.ON_SURFACE)
	M3.text_center(self, Rect2(200, 108, 560, 32), "Native follows your display during play.", 21, M3.ON_SURFACE_VARIANT)
	for i in Pacing.OPTIONS.size():
		var rate: int = Pacing.OPTIONS[i]
		var r := option_rect(i)
		var chosen := rate == pacing.preference
		RoundBox.fill(self, r, M3.PRIMARY if chosen else M3.SURFACE_CONTAINER_HIGHEST, 14.0)
		if chosen:
			M3.draw_icon(self, M3.Icon.CHECK, Rect2(r.position + Vector2(12, 17), Vector2(28, 28)), M3.ON_PRIMARY)
		if i == _focus:
			RoundBox.frame(self, r.grow(3), M3.GOLD, 3.0, 16.0)
		M3.text_center(self, r, _label(rate), 25, M3.ON_PRIMARY if chosen else M3.ON_SURFACE)
	var note := "Menus and questions use up to 30 FPS."
	if pacing.system_saver:
		note = "System power saving limits play to 30 FPS and idle to 15."
	elif pacing.preference == Pacing.SAVER:
		note = "Battery saver uses 30 FPS in play and 15 while idle."
	M3.text_center(self, Rect2(200, 446, 560, 44), note, 19, M3.PRIMARY)
