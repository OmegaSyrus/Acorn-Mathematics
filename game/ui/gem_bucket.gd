## The boss's bucket (2026-11-06, Terrence): a wooden pail heaped with the
## world's currency drops in from the top, tips over and pours it out, and
## each one counts into the "+N" box. Code drawn. The boss duel plays it
## after a win (game/fight/fight_screen.gd).
##
## The owner banks the gems; this only shows them. play() returns when the
## pour is done.
extends Node2D

const RoundBox := preload("res://game/ui/round_box.gd")
const WorldFrame := preload("res://game/ui/world_frame.gd")

const AT := Vector2(480, 330)
const DROP_S := 0.6
const POUR_S := 1.8
const TARGET := Vector2(480, 112)  # under the talk box (the dice are gone by then)
const OUTLINE := Color(0.08, 0.03, 0.03)
const INK := Color(0.96, 0.94, 0.9)

var count := 10
var world_id := ""  # the count sits in this world's frame (fiery box if none)
var gem_tex: Texture2D
var t := -1.0       # seconds since it appeared; -1 before
var shown := 0      # gems counted into the box so far
var _clock := 0.0


func play(n: int, tex: Texture2D) -> void:
	count = maxi(1, n)
	gem_tex = tex
	t = 0.0
	shown = 0
	Beeper.tone(523.0, 0.1)
	var end := DROP_S + POUR_S + 0.4
	while t < end:
		await get_tree().process_frame
		t += get_process_delta_time()
		var due := clampi(int(floor((t - DROP_S - 0.5) / (POUR_S / count))) + 1, 0, count)
		while shown < due:
			shown += 1
			Beeper.tone(1046.0 * pow(1.06, shown - 1), 0.07, -12.0)
	shown = count
	Beeper.good()


func _process(delta: float) -> void:
	_clock += delta
	if t >= 0.0:
		queue_redraw()


func _draw() -> void:
	if t < 0.0 or gem_tex == null:
		return
	var font := ThemeDB.fallback_font
	# it drops in with a bounce, then tips toward the corner
	var drop := clampf(t / DROP_S, 0.0, 1.0)
	var y := lerpf(-120.0, AT.y, 1.0 - pow(1.0 - drop, 3.0)) - 18.0 * sin(clampf((t - DROP_S) / 0.25, 0.0, 1.0) * PI)
	var tip := clampf((t - DROP_S - 0.2) / 0.3, 0.0, 1.0) * 0.55
	var c := Vector2(AT.x, y)
	draw_set_transform(c, tip, Vector2.ONE)
	var body := PackedVector2Array([Vector2(-58, -50), Vector2(58, -50), Vector2(44, 52), Vector2(-44, 52)])
	draw_colored_polygon(body, Color(0.55, 0.33, 0.17))
	for k in 4:
		var x := -40.0 + k * 27.0
		draw_line(Vector2(x, -48), Vector2(x * 0.78, 50), Color(0.38, 0.22, 0.11), 3.0)
	for hy in [-30.0, 30.0]:
		var hw := lerpf(56.0, 46.0, (hy + 50.0) / 100.0)
		draw_line(Vector2(-hw, hy), Vector2(hw, hy), Color(0.3, 0.3, 0.34), 6.0)
	draw_polyline(body + PackedVector2Array([body[0]]), OUTLINE, 4.0)
	draw_arc(Vector2(0, -50), 58.0, PI, TAU, 24, Color(0.3, 0.3, 0.34), 5.0)
	# the heap on top, while it is still full
	var left := count - shown
	for k in mini(left, 9):
		var gx := -44.0 + (k % 5) * 22.0 + (k / 5) * 11.0
		var gy := -60.0 - (k / 5) * 16.0 + 4.0 * sin(_clock * 6.0 + k)
		_gem(Vector2(gx, gy))
	draw_set_transform(Vector2.ZERO)
	# the gems in the air: from the lip to the box, one after another
	var lip := c + Vector2(58, -50).rotated(tip)
	var step := POUR_S / count
	for k in count:
		var u := (t - DROP_S - 0.5 - step * k + 0.5) / 0.5
		if u <= 0.0 or u >= 1.0:
			continue
		var mid := (lip + TARGET) / 2.0 + Vector2(0, -110)
		var p := lip.lerp(mid, u).lerp(mid.lerp(TARGET, u), u)
		_gem(p, absf(cos(u * TAU)) * 0.87 + 0.13)
	# the count, big, by the target
	var box := Rect2(TARGET - Vector2(70, 30), Vector2(140, 60))
	if not WorldFrame.draw(self, box, world_id):
		RoundBox.fire(self, box, _clock, 16.0)
	_gem(box.position + Vector2(28, 30))
	var pos := box.position + Vector2(44, 42)
	var text := "+%d" % shown
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 90, 32, 8, OUTLINE)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 90, 32, INK)


## One gem, drawn 1:1 so its pixels stay on the grid, narrowed to `turn` of
## its width as it spins.
func _gem(c: Vector2, turn := 1.0) -> void:
	var sz := gem_tex.get_size() * Vector2(roundf(turn * 20.0) / 20.0, 1.0)
	draw_texture_rect(gem_tex, Rect2((c - sz / 2.0).round(), sz), false)
