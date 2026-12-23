## One toy at a time. All state belongs to the open book, never the save.
extends RefCounted

const WorldTheme := preload("res://game/ui/world_theme.gd")
const SOUNDS := {
	"lava_caves": ["whiff", "poof"],
	"crystal_mines": ["peg", "gem"],
	"bog": ["land", "sink"],
	"mushroom_forest": ["hop", "heart_land"],
	"space": ["launch", "warble"],
}
const GOLD := Color("#ffdf75")
const FRAMES := 4
const NORMAL := 0.42
const SECRET := 0.90

var id := ""
var world := ""
var taps := 0
var elapsed := 0.0
var _strip: Texture2D
var _voice: AudioStreamPlayer
var _clip: AudioStream


func _stop_reaction() -> void:
	# Beeper recycles players, so never stop one that moved to another sound.
	if is_instance_valid(_voice) and _voice.stream == _clip:
		_voice.stop()
	_voice = null
	_clip = null


func reset() -> void:
	_stop_reaction()
	id = ""
	taps = 0
	_strip = null


func start(key: String, wid: String, size: Vector2) -> void:
	# No speed requirement. Three consecutive visits to the same portrait
	# trigger the gag even if the child watches each animation to the end.
	taps = taps % 3 + 1 if id == key else 1
	id = key
	world = wid
	elapsed = 0.0
	var special := taps == 3
	var sound := "book_secret_" + wid if special else "book_" + key
	var foe := str(WorldTheme.get_theme(wid)["boss"]) if key == wid else key
	var call := "enemy_" + foe
	# First the character, then the original toy sound, then the secret.
	_stop_reaction()
	if taps == 1 and Beeper.has_sound(call):
		_voice = Beeper.play(call, -2.0)
	elif Beeper.has_sound(sound):
		_voice = Beeper.play(sound)
	else:
		var fallback: String = SOUNDS[wid][1 if special else 0]
		var pitch := 0.78 if key == wid else 0.9 + float(key.hash() % 7) * 0.05
		_voice = Beeper.play(fallback, -4.0, pitch + (0.15 if taps == 2 else 0.0))
	_clip = _voice.stream if _voice != null else null
	_strip = null
	var path := "res://art/book/%s.png" % key
	if not special and ResourceLoader.exists(path):
		var strip := load(path) as Texture2D
		if strip != null and strip.get_size() == Vector2(size.x * FRAMES, size.y):
			_strip = strip


func advance(delta: float) -> void:
	elapsed += delta


func active() -> bool:
	return id != "" and elapsed < (SECRET if taps == 3 else NORMAL)


func draw(ci: CanvasItem, key: String, tex: Texture2D, win: Rect2, dst: Rect2, src: Rect2) -> void:
	if id != key or not active():
		ci.draw_texture_rect_region(tex, dst, src)
		_speaker(ci, win)
		return
	var t := elapsed / (SECRET if taps == 3 else NORMAL)
	if _strip != null:
		var frame := mini(FRAMES - 1, int(t * FRAMES))
		ci.draw_texture_rect_region(_strip, win, Rect2(Vector2(frame * win.size.x, 0), win.size))
	else:
		# Move the existing portrait within the frame without scaling the pixels.
		dst.position += _offset(t).round()
		var cut := dst.intersection(win)
		if cut.has_area():
			var sample := Rect2(src.position + cut.position - dst.position, cut.size)
			ci.draw_texture_rect_region(tex, cut, sample)
	if taps == 3:
		_gag(ci, win, t)
	else:
		var x := win.position.x + 15 if taps == 1 else win.end.x - 15
		_star(ci, Vector2(x, win.position.y + 32 + 32 * t).round(), GOLD)


func _offset(t: float) -> Vector2:
	var arc := sin(PI * t)
	if taps != 3:
		# Wind up, lunge, recover. Reverse direction on the second tap.
		return Vector2(sin(TAU * t) * (12 if taps == 1 else -12), -10 * arc)
	match world:
		"lava_caves":
			return Vector2(6 * sin(t * TAU * 5), 26 * arc)
		"crystal_mines":
			return Vector2(12 * sin(t * TAU * 3) * arc, 10 * arc)
		"bog":
			return Vector2(0, 140 * arc)
		"mushroom_forest":
			return Vector2(0, -absf(sin(t * PI * 3)) * 44 * (1 - t))
		_:
			return Vector2(14 * sin(TAU * t), -28 * arc)


func _gag(ci: CanvasItem, win: Rect2, t: float) -> void:
	var center := win.get_center()
	for i in 7:
		var s := float(i) / 6.0
		var x := center.x + (s - 0.5) * 96
		var p := Vector2(x, center.y + 56 - 108 * t).round()
		match world:
			"lava_caves":  # A sneeze throws sparks.
				p = center + Vector2((s - 0.5) * 92 * t, -56 * t + 10 * (i % 2))
				ci.draw_rect(Rect2(p.round(), Vector2(6, 12)), Color("#ff7530"))
				ci.draw_rect(Rect2(p.round() + Vector2(0, 6), Vector2(6, 6)), GOLD)
			"crystal_mines":  # Dazed stars.
				var angle := s * TAU * 6 / 7 + t * TAU
				_star(ci, (center + Vector2(48 * cos(angle), -42 + 13 * sin(angle))).round(), GOLD)
			"bog":  # Sinking bubbles.
				p.y += 11 * (i % 3)
				ci.draw_arc(p, 5 + i % 4, 0, TAU, 12, Color("#85ead4"), 2)
				ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(3, 3)), Color.WHITE)
			"mushroom_forest":  # A bouncing mushroom chorus.
				p.y = roundf(center.y + 51 - 20 * absf(sin(t * PI * 3 + i)))
				ci.draw_rect(Rect2(p + Vector2(-3, 0), Vector2(6, 8)), Color.WHITE)
				ci.draw_rect(Rect2(p - Vector2(7, 4), Vector2(14, 6)), Color("#f46377"))
				ci.draw_rect(Rect2(p - Vector2(4, 7), Vector2(8, 4)), Color("#f46377"))
			"space":  # Lift off through a starfield.
				p.y = roundf(center.y + 126 * (fposmod(t + i * 0.41, 1.0) - 0.5))
				_star(ci, p, Color("#a8deff"))


func _star(ci: CanvasItem, p: Vector2, color: Color) -> void:
	ci.draw_rect(Rect2(p - Vector2(2, 8), Vector2(4, 16)), color)
	ci.draw_rect(Rect2(p - Vector2(6, 2), Vector2(12, 4)), color)
	ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)


func _speaker(ci: CanvasItem, win: Rect2) -> void:
	var p := win.position + Vector2(16, 16)
	ci.draw_circle(p, 13, Color(0.07, 0.04, 0.08, 0.88))
	ci.draw_rect(Rect2(p - Vector2(8, 3), Vector2(5, 6)), GOLD)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(0, -7), p + Vector2(0, 7)]), GOLD)
	ci.draw_arc(p, 6, -0.9, 0.9, 5, GOLD, 2)
