## The letters for typing a name without a keyboard (2026-12-27, Steam Deck):
## four rows of big keys along the bottom of the screen, for a finger or the
## controller hand (game/pad_cursor.gd). A tablet has its own keyboard, and a
## PC with a real one can still use it; this is for a Deck, or a PC on a TV.
##
## The owner calls open() with the name so far and hears typed(text) after
## every key, then done(). As in a text box with everything selected, the
## first letter replaces the old name and the first Delete clears it. Letters
## are big at the start of each word, small after it; Shift flips that.
extends Node2D

signal typed(text: String)
signal done

const M3 := preload("res://game/ui/m3.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const RoundBox := preload("res://game/ui/round_box.gd")

const ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
const KEY := Vector2(66, 60)
const GAP := 6.0
const LEFT := 123.0
const TOP := 262.0
const PANEL := Rect2(112, 252, 736, 282)
const SHIFT := "shift"
const DELETE := "delete"
const SPACE := "space"
const DONE := "done"
const FLASH_S := 0.12

var text := ""
var max_len := 12
var fresh := true      # nothing typed yet: the first key replaces the text
var flipped := false   # Shift: the next letter's size is the other one
var _keys: Array = []  # [{id, rect}]
var _flash := ""
var _flash_t := 0.0


func _init() -> void:
	for y in ROWS.size():
		var row: String = ROWS[y]
		var x := LEFT + (10 - row.length()) * (KEY.x + GAP) / 2.0
		for i in row.length():
			_add(row[i], x + i * (KEY.x + GAP), y, KEY.x)
	# either side of the bottom letters, and the last row
	_add(SHIFT, LEFT, 2, 100.0)
	_add(DELETE, LEFT + 614.0, 2, 100.0)
	_add("'", LEFT, 3, KEY.x)
	_add("-", LEFT + 72.0, 3, KEY.x)
	_add(SPACE, LEFT + 144.0, 3, 354.0)
	_add(DONE, LEFT + 504.0, 3, 210.0)
	add_to_group(&"pad_focus")
	hide()


func _add(id: String, x: float, row: int, w: float) -> void:
	_keys.append({"id": id, "rect": Rect2(x, TOP + row * (KEY.y + GAP), w, KEY.y)})


func open(value: String, longest: int) -> void:
	text = value
	max_len = longest
	fresh = true
	flipped = false
	show()
	queue_redraw()


func close() -> void:
	hide()


func key_rect(id: String) -> Rect2:
	for k in _keys:
		if k["id"] == id:
			return k["rect"]
	return Rect2()


## What the controller can reach, starting in the middle of the letters; B
## means Done and X means Delete.
func pad_targets() -> Array:
	return _keys.map(func(k): return k["rect"])


func pad_focus() -> Rect2:
	return key_rect("G") if visible else Rect2()


func pad_back_rect() -> Rect2:
	return key_rect(DONE)


func pad_x_rect() -> Rect2:
	return key_rect(DELETE)


## Big letters start a name and every word in it.
func big() -> bool:
	var start := fresh or text.is_empty() or text.ends_with(" ") or text.ends_with("-") or text.ends_with("'")
	return start != flipped


func press(id: String) -> void:
	_flash = id
	_flash_t = FLASH_S
	queue_redraw()
	match id:
		DONE:
			done.emit()
			return
		SHIFT:
			flipped = not flipped
			return
		DELETE:
			text = "" if fresh else text.left(-1)
			fresh = false
		_:
			var c := " " if id == SPACE else (id if big() else id.to_lower())
			var base := "" if fresh else text
			if base.length() >= max_len or (c == " " and base.is_empty()):
				return
			text = base + c
			fresh = false
	flipped = false
	typed.emit(text)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not Pointer.is_press(event):
		return
	var p := Pointer.local_pos(self, event)
	if not PANEL.has_point(p):
		return
	get_viewport().set_input_as_handled()
	for k in _keys:
		# the gaps count too, so a finger between two keys still types one
		if (k["rect"] as Rect2).grow(GAP / 2.0).has_point(p):
			press(k["id"])
			return


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash = ""
			queue_redraw()


func _draw() -> void:
	RoundBox.fill(self, PANEL, M3.SURFACE_CONTAINER, 18.0)
	for k in _keys:
		var id: String = k["id"]
		var r: Rect2 = k["rect"]
		var col := M3.SURFACE_CONTAINER_HIGHEST
		var ink := M3.ON_SURFACE
		if id == DONE:
			col = M3.PRIMARY
			ink = M3.ON_PRIMARY
		elif id in [SHIFT, DELETE]:
			col = M3.SECONDARY_CONTAINER
			ink = M3.ON_SECONDARY_CONTAINER
		if id == _flash:
			col = col.lightened(0.25)
		RoundBox.fill(self, r, col, 12.0)
		match id:
			SHIFT:
				_arrow(r.get_center(), Vector2.UP, ink, big())
			DELETE:
				_arrow(r.get_center(), Vector2.LEFT, ink, true)
			SPACE:
				var c := r.get_center()
				draw_polyline(PackedVector2Array([c + Vector2(-60, -4), c + Vector2(-60, 8), c + Vector2(60, 8), c + Vector2(60, -4)]), ink, 3.0)
			DONE:
				M3.text_center(self, r, "Done", M3.LABEL, ink)
			_:
				M3.text_center(self, r, id if big() else id.to_lower(), M3.TITLE, ink)


## A block arrow: up for Shift (filled while the next letter is big), left
## for Delete.
func _arrow(c: Vector2, d: Vector2, ink: Color, filled: bool) -> void:
	var side := d.orthogonal()
	var tip := PackedVector2Array([c + d * 16, c + side * 16, c + side * 7, c + side * 7 - d * 13,
			c - side * 7 - d * 13, c - side * 7, c - side * 16])
	if filled:
		draw_colored_polygon(tip, ink)
	else:
		tip.append(tip[0])
		draw_polyline(tip, ink, 3.0)
