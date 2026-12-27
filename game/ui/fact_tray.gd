## Shared crossing and combat equation. Only known factors roll. The
## dividend / product is always plain text, never a die face above six.
extends Node2D

signal counted(value: int)

const Facts := preload("res://logic/core/facts.gd")
const DieView := preload("res://game/ui/die_view.gd")
const DiceDraw := preload("res://game/ui/dice_draw.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const Pointer := preload("res://game/ui/pointer.gd")

const GOLD := Color("ffda79")
const AQUA := Color("80ecff")
const DARK := Color("201728")
const HINT := Rect2(-174, 44, 348, 60)
const GAP := 136.0

var problem := {}
var dice: Array
var ready_to_count := false
var groups_visible := false
var answered := false
var lit := 0


func _ready() -> void:
	hide()


func clear() -> void:
	if visible:
		for die in dice:
			die.hide()
	hide()


func roll(p: Dictionary) -> void:
	problem = p
	answered = false
	ready_to_count = false
	groups_visible = p.dots
	lit = 0
	show()
	queue_redraw()
	# Reuse the screen's four dice and the equipped skin. In Lava and
	# the Bog, roll the matching addends first, then name the same groups.
	var n: int = p.groups if p.equal else p.dice.size()
	for i in dice.size():
		var die: DieView = dice[i]
		die.visible = i < n
		if not die.visible:
			continue
		die.slip = false
		die.pips = ""
		die.scale = Vector2.ONE * 0.68
		var x := 0.0 if p.op == "div" else (i - 1) * GAP
		if p.equal:
			x = (i - (n - 1) / 2.0) * 96.0
		die.position = position + Vector2(x, 0)
		die.roll_to(p.face if p.equal else p.dice[i], i * 0.12)
	var rolling := dice.slice(0, n)
	while not rolling.all(func(d): return d.face_on):
		await get_tree().process_frame
	if p.equal:
		queue_redraw()
		await get_tree().create_timer(0.8).timeout
		for d in dice:
			d.hide()
	else:
		for d in dice:
			if d.visible:
				d.set_cover("numeral", 0.15)
	ready_to_count = true
	queue_redraw()


func reveal() -> void:
	answered = true
	groups_visible = true
	lit = 0
	queue_redraw()


## The controller's target (game/pad_cursor.gd): the groups under the sum.
func pad_targets() -> Array:
	return [HINT] if ready_to_count and not answered else []


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not ready_to_count or answered or not Pointer.is_press(event):
		return
	if not HINT.has_point(Pointer.local_pos(self, event)):
		return
	get_viewport().set_input_as_handled()
	if not groups_visible:
		groups_visible = true
	else:
		# Skip count whole groups for ×. For ÷, count the dots in one share.
		if problem.op == "mul":
			lit = lit % problem.groups + 1
			counted.emit(lit * problem.face)
		else:
			lit = lit % problem.face + 1
			counted.emit(lit)
	queue_redraw()


func _draw() -> void:
	if not ready_to_count:
		if problem.equal and dice[problem.groups - 1].face_on:
			for i in range(1, problem.groups):
				_text(Vector2((i - problem.groups / 2.0) * 96.0, 0), "+", 32, GOLD)
		return
	var terms := Facts.terms(problem, answered)
	var unknown := 2 if problem.op == "factor" else 4
	var colour := AQUA if problem.op == "div" else GOLD
	for i in terms.size():
		if not problem.equal and ((i == 0 and problem.op != "div") or (i == 2 and problem.op != "factor")):
			continue  # a rolling numeral die
		var c := Vector2((i - 2) * GAP / 2.0, 0)
		var ink := Color.WHITE
		if i == unknown:
			ink = Color("92ffad") if answered else GOLD
			RoundBox.glass(self, Rect2(c - Vector2(44, 34), Vector2(88, 68)), ink, 13)
		elif i == 1:
			ink = colour
		_text(c, terms[i], 52 if i % 2 == 0 else 46, ink)
	if groups_visible:
		_draw_groups(colour)
	else:
		RoundBox.glass(self, HINT.grow(-4), colour, 16, Color("28223aed"))
		var prompt := "Tap for %d groups" % problem.groups if problem.groups > 1 else "Tap for 1 group"
		if problem.op != "mul":
			prompt = "Tap to share %d in %d groups" % [problem.total, problem.groups]
		_text(HINT.get_center(), prompt, 22, colour)


func _draw_groups(colour: Color) -> void:
	var n: int = problem.groups
	var gap := minf(84.0, 350.0 / n)
	var size := minf(48.0, gap - 20)
	for i in n:
		var c := Vector2((i - (n - 1) / 2.0) * gap, HINT.get_center().y)
		if i > 0 and problem.op == "mul":
			_text(c - Vector2(gap / 2, 0), "+", 22, GOLD)
		# Up to four matching dice. Larger tables use circles of dots.
		var square: bool = problem.equal or n <= 2
		if square:
			var rect := Rect2(c - Vector2.ONE * size * 0.5, Vector2.ONE * size)
			RoundBox.fill(self, rect, DiceDraw.FACE, size * 0.18)
			RoundBox.frame(self, rect, DARK, 2, size * 0.18)
		else:
			draw_circle(c, size * 0.62, DARK)
			draw_circle(c, size * 0.56, DiceDraw.FACE)
		var selected := i < lit if problem.op == "mul" else i == 0 and lit > 0
		if selected:
			var half := size * 0.56
			RoundBox.frame(self, Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2),
					colour, 4, 10.0 if square else half)
		for j in problem.face:
			var point: Vector2 = DiceDraw.PIPS[problem.face][j]
			var on: bool = selected and (problem.op == "mul" or j < lit)
			draw_circle(c + Vector2(point.x, -point.y) * size * 0.5, size * 0.1, Color("dc620c") if on else DARK)


func _text(c: Vector2, s: String, size: int, ink: Color) -> void:
	var at := c + Vector2(-180, size * 0.34)
	draw_string_outline(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_CENTER, 360, size, 6, DARK)
	draw_string(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_CENTER, 360, size, ink)
