## The cozy backdrop for the menus (Shop, Scrapbook, world map, Who is
## playing, profiles; Terrence 2026-12-18: "our ux menu and buttons need a
## nice cozy pixel background"): the hollow inside the great oak from the
## main menu, lit by a lantern, with a round window of leaves.
##
## Art: art/menu/cozy-den.png, PixelLab Pro 480x270 drawn at 2x like every
## background (art grid plan). Drawn here on the same 2x grid: the lantern's
## warm flicker, dust motes drifting in the window light, and now and then a
## leaf blowing in past the window.
##
## A screen adds this as its first child; it draws behind the screen
## (show_behind_parent), so buttons and cards always sit on top, and it
## never takes a tap. `dim` darkens it so text and cards stay easy to read.
extends Node2D

const BG := preload("res://art/menu/cozy-den.png")
const PX := 2.0
const DESIGN := Vector2(960, 540)
## Outside the picture (very tall or very wide screens): the bark's own dark.
const EDGE := Color(0.13, 0.08, 0.05)
## Where the lantern and the window are, in design units, measured on the picture.
const LANTERN := Vector2(796, 136)
const WINDOW := Vector2(140, 250)
const WINDOW_R := 82.0
const MOTE := Color(1.0, 0.93, 0.7)
const LEAF_COLS := [Color(0.42, 0.62, 0.22), Color(0.6, 0.72, 0.3), Color(0.85, 0.6, 0.22)]

var dim := 0.38
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _motes: Array = []   # [pos, speed, phase]
var _leaf := {}          # one leaf at a time: {pos, vel, spin, col}
var _next_leaf := 3.0


static func make(dim_by := 0.38) -> Node2D:
	var s: Node2D = load("res://game/ui/cozy_scene.gd").new()
	s.dim = dim_by
	return s


func _ready() -> void:
	show_behind_parent = true
	z_index = 0
	_rng.seed = 1218
	for i in 14:
		_motes.append([WINDOW + Vector2(_rng.randf_range(-70, 220), _rng.randf_range(-70, 160)),
				_rng.randf_range(4.0, 10.0), _rng.randf() * TAU])


func _process(delta: float) -> void:
	_t += delta
	for m in _motes:
		m[0] += Vector2(sin(_t * 0.7 + m[2]) * 3.0, -m[1]) * delta
		if m[0].y < WINDOW.y - 110:
			m[0] = WINDOW + Vector2(_rng.randf_range(-60, 230), _rng.randf_range(60, 170))
	_next_leaf -= delta
	if _leaf.is_empty() and _next_leaf <= 0.0:
		_leaf = {"pos": WINDOW + Vector2(-20, _rng.randf_range(-50, 10)), "vel": Vector2(_rng.randf_range(36, 60), 18),
				"spin": _rng.randf() * TAU, "col": LEAF_COLS[_rng.randi() % LEAF_COLS.size()]}
	if not _leaf.is_empty():
		_leaf["pos"] += (_leaf["vel"] + Vector2(0, sin(_t * 3.0) * 16.0)) * delta
		_leaf["spin"] += delta * 3.0
		if _leaf["pos"].y > 470 or _leaf["pos"].x > 420:
			_leaf = {}
			_next_leaf = _rng.randf_range(5.0, 11.0)
	queue_redraw()


func _snap(p: Vector2) -> Vector2:
	return (p / PX).floor() * PX


func _draw() -> void:
	draw_rect(Rect2(-480, -100, 1920, 740), EDGE)
	draw_texture_rect(BG, Rect2(Vector2.ZERO, DESIGN), false)
	# the lantern breathes: three stepped rings of warm light on the 2x grid
	var flick := 0.75 + 0.15 * sin(_t * 5.3) + 0.1 * sin(_t * 11.7)
	for k in 3:
		var r := (34.0 + k * 22.0) * (0.95 + 0.05 * flick)
		_pixel_disc(LANTERN, r, Color(1.0, 0.78, 0.35, 0.07 * flick))
	# dust motes in the window's light
	for m in _motes:
		var d: float = (m[0] as Vector2).distance_to(WINDOW + Vector2(60, 40))
		var a := clampf(1.0 - d / 230.0, 0.0, 1.0) * (0.55 + 0.45 * sin(_t * 2.0 + m[2]))
		if a > 0.05:
			draw_rect(Rect2(_snap(m[0]), Vector2(PX, PX)), Color(MOTE, a))
	if not _leaf.is_empty():
		var p := _snap(_leaf["pos"])
		var wide := absf(cos(_leaf["spin"])) > 0.5
		var s := Vector2(PX * 3, PX * 2) if wide else Vector2(PX * 2, PX * 3)
		draw_rect(Rect2(p, s), _leaf["col"])
		draw_rect(Rect2(p + Vector2(s.x - PX, 0), Vector2(PX, PX)), (_leaf["col"] as Color).darkened(0.3))
	if dim > 0.0:
		draw_rect(Rect2(-480, -100, 1920, 740), Color(0.06, 0.03, 0.02, dim))


## A filled disc made of whole background pixels (no smooth edge).
func _pixel_disc(c: Vector2, r: float, col: Color) -> void:
	var rows := int(r / PX)
	for j in range(-rows, rows + 1):
		var y := j * PX
		var half := floorf(sqrt(maxf(r * r - y * y, 0.0)) / PX) * PX
		if half > 0.0:
			draw_rect(Rect2(_snap(c + Vector2(-half, y)), Vector2(half * 2.0, PX)), col)
