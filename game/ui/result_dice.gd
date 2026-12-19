## The black result die after the "=" (the Level 2 ramp sheet, Terrence
## 2026-12-14): "When the player clicks the pips on the first die with green
## pips, a die with black pips of the same number should appear after the =
## sign. As they click the red pips on the die after the - sign, the die
## after the = sign should rotate (like a die rolling) to show the value of
## the green pips selected minus the number of red pips selected."
##
## It shows green pips lit less red pips lit, in black pips. A die holds at
## most 6, so a bigger count fills the first die to 6 and goes on in a second
## (8 = 6 and 2), up to three dice (18, Space's boss). A count that grows
## (a green pip) pops the die; one that shrinks (a red pip) rolls it in place.
## Nothing shows at 0 or below. The dice can't be tapped.
extends Node2D

const DieView := preload("res://game/ui/die_view.gd")

const MAX_DICE := 3
const POP_S := 0.18

var dice: Array = []
## The count on show (0 = no dice).
var value := 0
var die_scale := 1.0
## Centre to centre of two result dice.
var gap := 104.0


func _ready() -> void:
	for i in MAX_DICE:
		var d := DieView.new()
		d.pips = "black"
		d.visible = false
		add_child(d)
		dice.append(d)


## The faces that show count v: sixes first, the rest last (8 = 6, 2).
static func faces(v: int) -> Array:
	var out := []
	var rest := v
	while rest > 0 and out.size() < MAX_DICE:
		out.append(mini(6, rest))
		rest -= 6
	return out


## How many result dice a count up to v needs (at least 1).
static func slots(v: int) -> int:
	return clampi(ceili(v / 6.0), 1, MAX_DICE)


## Where the dice sit: the first at this node's position, the rest to the
## right, `g` apart, drawn at scale s.
func place(s: float, g: float) -> void:
	die_scale = s
	gap = g
	for i in dice.size():
		dice[i].position = Vector2(g * i, 0)
		dice[i].scale = Vector2(s, s)


## The middle of the dice that show now (local x), for the number under them.
func middle_x() -> float:
	return gap * (maxi(1, faces(value).size()) - 1) / 2.0


## Shows count v. roll: the dice that change roll in place (else they pop).
## Left out, a smaller count rolls and a bigger one pops.
func show_value(v: int, roll := -1) -> void:
	var rolling := v < value if roll < 0 else roll == 1
	var f := faces(v)
	for i in dice.size():
		var d: DieView = dice[i]
		if i >= f.size():
			d.visible = false
			continue
		if not d.visible:
			d.visible = true
			d.show_still(int(f[i]))
			_pop(d)
		elif d.value != int(f[i]) or not d.face_on:
			if rolling:
				d.turn_to(int(f[i]))
			else:
				d.show_still(int(f[i]))
				_pop(d)
	value = maxi(0, v)


func clear() -> void:
	value = 0
	for d in dice:
		d.visible = false


func _pop(d: DieView) -> void:
	var s := Vector2(die_scale, die_scale)
	d.scale = s * 0.6
	create_tween().tween_property(d, "scale", s, POP_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Where n dice (green, then the red last), their signs, the "=" and r
## result dice sit in a row between x0 and x1 (Level 2). Returns {scale,
## xs, ops, eq, res, gap, font}: die centres, sign centres, the "=", the
## first result die's centre and the gap between result dice.
static func row_layout(n: int, r: int, x0: float, x1: float, max_scale := 1.0) -> Dictionary:
	var units := 1.4 + 1.5 * n + 1.08 * (r - 1)
	var w := minf(96.0 * max_scale, (x1 - x0 - 16.0) / units)
	var s := w / 96.0
	var left := (x0 + x1) / 2.0 - units * w / 2.0
	var xs := []
	var ops := []
	for i in n:
		xs.append(left + w / 2.0 + i * 1.5 * w)
		if i > 0:
			ops.append(left + w / 2.0 + (i - 0.5) * 1.5 * w)
	var eq: float = xs[n - 1] + 0.95 * w
	return {"scale": s, "xs": xs, "ops": ops, "eq": eq, "res": eq + 0.95 * w, "gap": 1.08 * w,
			"font": int(clampf(64.0 * s, 36.0, 64.0))}
