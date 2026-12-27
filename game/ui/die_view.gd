## A die that tumbles, lands, turns its top face to the camera and holds it
## face on (plan section 04). A real 3D cube projected to 2D, with the pixel
## art faces mapped onto every side, so the art is on the cube the whole way
## through the roll and the face that lands is the same 96 px art.
## While face on, the child can tap each dot to count it.
##
## The cube is solid: a face is drawn only when it really faces the camera
## (under perspective that is normal.z > 1 / FOCAL, not > 0), and the faces
## that are drawn go back to front, so none shows through another or pops.
extends Node2D

signal landed
signal pip_tapped(count: int)
## A tap on a covered die (the miniboss rules' dark or numeral cover).
signal peeked

const DiceDraw := preload("res://game/ui/dice_draw.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const DiceSkins := preload("res://game/ui/dice_skins.gd")
const DiceEffects := preload("res://game/ui/dice_effects.gd")
const Store := preload("res://logic/core/store.gd")
const Look := preload("res://game/ui/look.gd")

const ART := "res://art/lava/"
const HALF := 36.0  # a face on die is 96 px at this size (HALF * FOCAL / (FOCAL - 1) = 48)
const FOCAL := 4.0
const GRID := 4  # each face is cut into GRID x GRID quads so the art follows the perspective
static var _uv := PackedVector2Array()
static var _indices := PackedInt32Array()
static var _landed := {}
const TUMBLE_S := 0.95
const SETTLE_S := 0.15
const TURN_S := 0.35
const TILT := -0.9  # radians the landed die leans back before turning to camera
const FROM := Vector2(-170, -60)
const NORMALS := {
	1: Vector3(0, 0, 1), 6: Vector3(0, 0, -1),
	2: Vector3(1, 0, 0), 5: Vector3(-1, 0, 0),
	3: Vector3(0, 1, 0), 4: Vector3(0, -1, 0),
}
## Pip centers of the face art, in its 96 px frame, centered on 0, y down.
const ART_PIPS := {
	1: [Vector2(0, 0)],
	2: [Vector2(21, -21), Vector2(-21, 21)],
	3: [Vector2(21, -21), Vector2(0, 0), Vector2(-21, 21)],
	4: [Vector2(-21, -21), Vector2(21, -21), Vector2(-21, 21), Vector2(21, 21)],
	5: [Vector2(-21, -21), Vector2(21, -21), Vector2(0, 0), Vector2(-21, 21), Vector2(21, 21)],
	6: [Vector2(-21, -21), Vector2(-21, 0), Vector2(-21, 21), Vector2(21, -21), Vector2(21, 0), Vector2(21, 21)],
}
const ART_EDGE := Color(0.1, 0.06, 0.12)  # the art's outline, filled under its rounded corners
const LIT := Color(1.0, 0.8, 0.1)
const RoundBox := preload("res://game/ui/round_box.gd")
## How long a tap on a covered die shows its dots.
const PEEK_S := 1.6

## The tray allows a new red tap only while there is something to subtract.
var can_take_away: Callable
## The red die (the one taken away). Setting it swaps the face art.
var slip := false:
	set(v):
		slip = v
		_load_art()
## The Level 2 ramp sheet's pip colours (DiceSkins.pip_face): "" the skin,
## "green" a die added, "red" a die taken away, "black" the result die.
var pips := "":
	set(v):
		pips = v
		_load_art()
## The store skin to draw; "" uses the equipped one (Look.dice_id).
var skin := "":
	set(v):
		skin = v
		_load_art()
var value := 1
var face_on := false
var countable := false
var numeral_alpha := 0.0:
	set(v):
		numeral_alpha = v
		queue_redraw()
## A cover over the landed face (Phase 0 miniboss rules, logic/fight/duel.gd):
## "" none or "numeral" (the die written as its number). cover_alpha fades it.
var cover := "":
	set(v):
		cover = v
		queue_redraw()
var cover_alpha := 0.0:
	set(v):
		cover_alpha = v
		queue_redraw()
var _peek_tw: Tween
var _turn_tw: Tween
var q := Quaternion.IDENTITY
var offset := Vector2.ZERO
var lit := []
## A gold glow round the whole die (0..1): Ellwynn's count-on starts from it.
var glow := 0.0:
	set(v):
		glow = v
		queue_redraw()
## face value -> Texture2D (96 x 96, pips at 27/48/69 px).
var face_art := {}
var _frames := {}  # face value -> [normal, tangent, bitangent] in die space
var _cosmetic := RandomNumberGenerator.new()  # look only, never game logic
var _theme := ""
var _loaded_skin := ""
var _loaded_pips := ""
var _loaded_slip := false
var _idle := ""  # the skin's always-on look (DiceEffects idle kinds)
var _idle_t := 0.0
var _see := false  # a see-through skin: no dark fill under its faces
var _accent_t := 1.0
var _accent: Tween


## Share the grid across all dice. A tumbling face needs 25 projected
## vertices and one indexed draw, with the same diagonal as draw_polygon.
static func _static_init() -> void:
	var side := GRID + 1
	for y in side:
		for x in side:
			_uv.append(Vector2(x, y) / GRID)
			if x < GRID and y < GRID:
				var a := y * side + x
				_indices.append_array([a + side, a, a + 1, a + 1, a + side + 1, a + side])


func _ready() -> void:
	for v in NORMALS:
		var fq := face_quat(v)
		var inv := fq.inverse()
		_frames[v] = [NORMALS[v], inv * Vector3.RIGHT, inv * Vector3.UP]
	if face_art.is_empty():
		_load_art()
	show_still(1)


## The equipped skin's faces (the classic skin is the wood and red art);
## the red die stays red in every skin.
func _load_art() -> void:
	var id := skin if skin != "" else Look.dice_id
	if not face_art.is_empty() and id == _loaded_skin and slip == _loaded_slip and pips == _loaded_pips:
		return
	_loaded_skin = id
	_loaded_slip = slip
	_loaded_pips = pips
	face_art = {}
	_theme = "" if slip or pips != "" else DiceEffects.THEMES.get(id, "")
	_idle = "" if slip or pips != "" else DiceEffects.idle_kind(id)
	var it := Store.item(Store.catalog(), id)
	_see = not slip and pips == "" and not it.is_empty() and float(it.get("look", {}).get("alpha", 1.0)) < 1.0
	set_process(_idle != "")
	for v in range(1, 7):
		if pips != "":
			face_art[v] = DiceSkins.pip_face(pips, v)
		else:
			face_art[v] = DiceSkins.face(id, v, slip)
	queue_redraw()


## The rotation that shows face v to the camera, upright.
static func face_quat(v: int) -> Quaternion:
	var n: Vector3 = NORMALS[v]
	if n.z < -0.5:
		return Quaternion(Vector3.UP, PI)
	if n.z > 0.5:
		return Quaternion.IDENTITY
	return Quaternion(n, Vector3(0, 0, 1))


func show_still(v: int) -> void:
	if _turn_tw != null and _turn_tw.is_valid():
		_turn_tw.kill()
	value = v
	q = face_quat(v)
	face_on = true
	offset = Vector2.ZERO
	_reset_lit()
	queue_redraw()


## Tumbles in from `from` (local to where the die sits) and lands on v.
func roll_to(v: int, delay := 0.0, from := FROM) -> void:
	if _accent != null:
		_accent.kill()
	_accent_t = 1.0
	value = v
	face_on = false
	countable = false
	numeral_alpha = 0.0
	if _peek_tw != null:
		_peek_tw.kill()
	cover = ""
	cover_alpha = 0.0
	_reset_lit()
	var q_final := face_quat(v)
	var q_land := Quaternion(Vector3.RIGHT, TILT) * q_final
	var axis := Vector3(_cosmetic.randf_range(-1, 1), _cosmetic.randf_range(-1, 1), _cosmetic.randf_range(-1, 1))
	if axis.length() < 0.1:
		axis = Vector3(1, 1, 0)
	axis = axis.normalized()
	var spin := TAU * _cosmetic.randi_range(2, 3) + _cosmetic.randf_range(0, PI)
	q = q_land * Quaternion(axis, spin)
	offset = from
	visible = true
	queue_redraw()
	if delay > 0:
		await get_tree().create_timer(delay).timeout
	var tumble := func(t: float) -> void:
		if _theme == "ghost":
			self_modulate.a = 1.0 - 0.9 * sin(PI * t)
		var e := 1.0 - pow(1.0 - t, 3.0)
		q = q_land * Quaternion(axis, spin * (1.0 - e))
		offset = from.lerp(Vector2.ZERO, e) + Vector2(0, -absf(sin(t * PI * 3.0)) * 46.0 * (1.0 - t))
		queue_redraw()
	var turn := func(t: float) -> void:
		q = q_land.slerp(q_final, t * t * (3.0 - 2.0 * t))
		queue_redraw()
	var tw := create_tween()
	tw.tween_method(tumble, 0.0, 1.0, TUMBLE_S)
	tw.tween_interval(SETTLE_S)
	tw.tween_method(turn, 0.0, 1.0, TURN_S)
	await tw.finished
	q = q_final
	offset = Vector2.ZERO
	face_on = true
	queue_redraw()
	if not _theme.is_empty():
		# Accent only the leading roll so four dice never play four chimes.
		if delay == 0.0:
			var cue := "dice_" + _theme
			# the autoload by path: tests load this script without autoloads
			var beeper := get_node_or_null("/root/Beeper")
			if beeper != null:
				beeper.play(cue if beeper.has_sound(cue) else DiceEffects.SOUNDS[_theme], -9.0)
		_accent = create_tween()
		_accent.tween_method(_advance_accent, 0.0, 1.0, DiceEffects.DURATION)
	landed.emit()


## The result die's roll (Terrence 2026-12-14: "the die after the = sign
## should rotate, like a die rolling"): a quick tumble where it stands that
## lands face on at v. Tap counting stays off on it.
func turn_to(v: int, dur := 0.45) -> void:
	if _turn_tw != null and _turn_tw.is_valid():
		_turn_tw.kill()
	value = v
	_reset_lit()
	face_on = false
	var q_final := face_quat(v)
	var axis := Vector3(_cosmetic.randf_range(-1, 1), _cosmetic.randf_range(-1, 1), 0.3).normalized()
	var spin := TAU + _cosmetic.randf_range(0.3, 1.2)
	var hop := func(t: float) -> void:
		var e := 1.0 - pow(1.0 - t, 2.0)
		q = q_final * Quaternion(axis, spin * (1.0 - e))
		offset = Vector2(0, -sin(t * PI) * 14.0)
		queue_redraw()
	_turn_tw = create_tween()
	_turn_tw.tween_method(hop, 0.0, 1.0, dur)
	await _turn_tw.finished
	if value != v:
		return
	q = q_final
	offset = Vector2.ZERO
	face_on = true
	queue_redraw()


func _advance_accent(t: float) -> void:
	_accent_t = t
	queue_redraw()


func show_numeral() -> void:
	countable = false
	create_tween().tween_property(self, "numeral_alpha", 1.0, 0.4)


## Puts the cover on (or fades it in over `fade` seconds).
func set_cover(kind: String, fade := 0.0) -> void:
	if _peek_tw != null:
		_peek_tw.kill()
	cover = kind
	if fade <= 0.0 or kind == "":
		cover_alpha = 1.0 if kind != "" else 0.0
	else:
		_peek_tw = create_tween()
		_peek_tw.tween_property(self, "cover_alpha", 1.0, fade)


## Lifts the cover for good (the answer is in: dots and number both show).
func lift_cover() -> void:
	if _peek_tw != null:
		_peek_tw.kill()
	if cover == "":
		return
	_peek_tw = create_tween()
	_peek_tw.tween_property(self, "cover_alpha", 0.0, 0.3)


## A peek: the cover slides off for PEEK_S, then back on.
func peek() -> void:
	if _peek_tw != null:
		_peek_tw.kill()
	_peek_tw = create_tween()
	_peek_tw.tween_property(self, "cover_alpha", 0.0, 0.15)
	_peek_tw.tween_interval(PEEK_S)
	_peek_tw.tween_property(self, "cover_alpha", 1.0, 0.3)


func _reset_lit() -> void:
	lit = []
	for i in DiceDraw.PIPS[value].size():
		lit.append(false)
	glow = 0.0


## Ellwynn's count (game/ellwynn.gd say_counting): pip i lights up, as if
## the child had tapped it. Out of range does nothing.
func light_pip(i: int) -> void:
	if i >= 0 and i < lit.size():
		lit[i] = true
		queue_redraw()


## Every pip lit and the die glowing: the first die of a count-on.
func light_all() -> void:
	for i in lit.size():
		lit[i] = true
	glow = 1.0


## Green dots add, red dots take away. This applies with or without
## a visible result die.
static func lit_signed(dice: Array) -> int:
	var n := 0
	for d in dice:
		if not is_instance_valid(d) or not d.visible:
			continue
		for l in d.lit:
			if l:
				n += -1 if d.slip else 1
	return n


func clear_lit() -> void:
	for i in lit.size():
		lit[i] = false
	glow = 0.0


func _project(p: Vector3) -> Vector2:
	var w := q * p
	var k := FOCAL / (FOCAL - w.z)
	return offset + Vector2(w.x, -w.y) * k * HALF


## A point on face v, from art pixels (96 px frame centered on 0, y down).
func _on_face(v: int, px: Vector2, lift := 1.001) -> Vector2:
	var fr: Array = _frames[v]
	return _project(fr[0] * lift + fr[1] * (px.x / 48.0) - fr[2] * (px.y / 48.0))


func _process(delta: float) -> void:
	_idle_t += delta
	if face_on and cover_alpha == 0.0 and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if glow > 0.0 and face_on:
		RoundBox.fill(self, Rect2(offset - Vector2(58, 58), Vector2(116, 116)), Color(LIT, 0.55 * glow), 22.0)
	var idle_on := _idle != "" and face_on and cover_alpha == 0.0
	if idle_on:
		draw_set_transform(offset)
		DiceEffects.draw_idle_back(self, _idle, _idle_t)
		draw_set_transform(Vector2.ZERO)
	if face_on:
		_draw_art_face(value, Color.WHITE)
	else:
		var front := []
		for v in _frames:
			var nz := (q * (_frames[v][0] as Vector3)).z
			if nz > 1.0 / FOCAL + 0.001:
				front.append([nz, v])
		front.sort_custom(func(a, b): return a[0] < b[0])
		for f in front:
			var light: float = 0.55 + 0.45 * f[0]
			_draw_art_face(f[1], Color(light, light, light))
	if face_on:
		if _accent_t < 1.0 and cover_alpha == 0.0:
			DiceEffects.draw(self, _theme, _accent_t)
		if idle_on:
			draw_set_transform(offset)
			DiceEffects.draw_idle_front(self, _idle, _idle_t)
			draw_set_transform(Vector2.ZERO)
		var pts: Array = ART_PIPS[value]
		for i in pts.size():
			if lit[i]:
				var ring := PackedVector2Array()
				for s in 12:
					var a := TAU * s / 12.0
					ring.append(_on_face(value, pts[i] + Vector2(cos(a), sin(a)) * (11.0 if pips != "" else 9.0), 1.002))
				draw_colored_polygon(ring, LIT)
				if pips != "":
					# a gold ring round the pip: its colour (green or red)
					# still shows once tapped
					var dot := PackedVector2Array()
					for k in 12:
						var b := TAU * k / 12.0
						dot.append(_on_face(value, pts[i] + Vector2(cos(b), sin(b)) * 6.0, 1.003))
					draw_colored_polygon(dot, Color(DiceSkins.PIP_LOOKS.get(pips, "#141014")))
	if cover != "" and cover_alpha > 0.0 and face_on:
		_draw_cover()
	if numeral_alpha > 0.0 and face_on:
		# under the die, so it never runs into a sign between two dice
		draw_string_outline(ThemeDB.fallback_font, Vector2(-40, 82), str(value), HORIZONTAL_ALIGNMENT_CENTER, 80, 40, 7,
				Color(0.08, 0.04, 0.06, numeral_alpha))
		draw_string(ThemeDB.fallback_font, Vector2(-40, 82), str(value), HORIZONTAL_ALIGNMENT_CENTER, 80, 40,
				Color(1, 1, 1, numeral_alpha))


## The cover over the face-on die: a plain face with the die's number
## written big on it.
func _draw_cover() -> void:
	var r := Rect2(offset - Vector2(48, 48), Vector2(96, 96))
	var a := cover_alpha
	var font := ThemeDB.fallback_font
	RoundBox.fill(self, r.grow(3), Color(ART_EDGE, a), 16.0)
	var face := Color(0.96, 0.94, 0.88) if not slip else Color(0.82, 0.2, 0.14)
	var ink := Color(0.08, 0.05, 0.06) if not slip else Color(1, 1, 1)
	RoundBox.fill(self, r, Color(face, a), 14.0)
	draw_string(font, r.position + Vector2(0, 74), str(value), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 72, Color(ink, a))


## The face art mapped onto one side of the cube, cut into a grid so it
## bends with the perspective instead of shearing.
func _draw_art_face(v: int, light: Color) -> void:
	var fr: Array = _frames[v]
	var n: Vector3 = fr[0]
	var t: Vector3 = fr[1]
	var b: Vector3 = fr[2]
	# Reuse the six final poses for pips, idle skins and landing effects.
	# Keeping the original grid at rest preserves subpixel edge sampling.
	var points: PackedVector2Array
	if face_on and _landed.has(v):
		points = _landed[v]
	else:
		points.resize(_uv.size())
		for i in _uv.size():
			var c := _uv[i]
			points[i] = _project(n + t * (c.x * 2.0 - 1.0) + b * (1.0 - c.y * 2.0))
		if face_on:
			_landed[v] = points
	if not _see:
		var corners := PackedVector2Array([points[0], points[GRID], points[-1], points[-1 - GRID]])
		draw_colored_polygon(corners, ART_EDGE * light)
	var tex: Texture2D = face_art[v]
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, points, PackedColorArray([light]),
			_uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## Face-on pip centers in local coordinates, for tap-to-count.
func pip_points() -> Array:
	var out := []
	for p in ART_PIPS[value]:
		out.append(_on_face(value, p))
	return out


## The controller's targets (game/pad_cursor.gd): a covered die whole (A
## peeks), else the next dot to count, so A, A, A counts them one by one.
func pad_targets() -> Array:
	if not (face_on and visible):
		return []
	if cover != "" and cover_alpha > 0.5:
		return [_cover_rect()]
	if countable:
		var pts := pip_points()
		for i in pts.size():
			if not lit[i]:
				return [Rect2(pts[i] - Vector2(10, 10), Vector2(20, 20))]
	return []


func _cover_rect() -> Rect2:
	return Rect2(offset - Vector2(52, 52), Vector2(104, 104))


func _unhandled_input(event: InputEvent) -> void:
	if not (face_on and visible) or not Pointer.is_press(event):
		return
	var local := Pointer.local_pos(self, event)
	if cover != "" and cover_alpha > 0.5:
		# a covered die: a tap anywhere on it peeks at the dots
		if _cover_rect().has_point(local):
			get_viewport().set_input_as_handled()
			peek()
			peeked.emit()
		return
	if not countable:
		return
	var pts := pip_points()
	for i in pts.size():
		if local.distance_to(pts[i]) <= 20.0:
			get_viewport().set_input_as_handled()
			if not lit[i]:
				if slip and can_take_away.is_valid() and not can_take_away.call():
					return
				lit[i] = true
			var count := 0
			for l in lit:
				if l:
					count += 1
			queue_redraw()
			pip_tapped.emit(count)
			return
