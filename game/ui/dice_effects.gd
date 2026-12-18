## Optional landing accents, also used on the shop cards. Each effect lives
## on the rim or above it, outside the 96 px die's countable pips.
extends RefCounted

const THEMES := {
	"gold": "gold", "steel": "lightning", "sapphire": "frost", "emerald": "dragon",
	"night": "ghost", "lava": "lava", "rainbow": "rainbow", "galaxy": "galaxy",
}
const SOUNDS := {
	"gold": "coin", "lightning": "peg_mod", "frost": "gem", "dragon": "launch",
	"ghost": "whiff", "lava": "poof", "rainbow": "reveal", "galaxy": "lantern",
}
const DURATION := 0.65
static var _strips := {}


## Replace a drawn accent with eight transparent frames, all centred on the die.
static func strip(theme: String) -> Texture2D:
	if not _strips.has(theme):
		var path := "res://art/dice/fx/" + theme + ".png"
		var sheet: Texture2D = load(path) if ResourceLoader.exists(path) else null
		_strips[theme] = sheet if sheet != null and sheet.get_size() == Vector2(1280, 160) else null
	return _strips[theme]


static func draw(canvas: CanvasItem, theme: String, t: float) -> void:
	if theme.is_empty() or t < 0.0 or t >= 1.0:
		return
	var tex := strip(theme)
	if tex != null:
		canvas.draw_texture_rect_region(tex, Rect2(-80, -80, 160, 160),
				Rect2(floori(t * 8.0) * 160, 0, 160, 160))
		return
	var alpha := sin(t * PI)
	match theme:
		"gold", "galaxy":
			for i in 6:
				var x := fposmod(i * 41.0 + t * 28.0, 78.0) - 39.0
				var y := -39.0 if i % 2 == 0 else 39.0
				var col := Color("#ffe04e") if theme == "gold" else Color("#93ceff")
				var size := 3 + roundi(4.0 * absf(sin(i + t * TAU)))
				var c := Vector2(roundf(x), y)
				canvas.draw_rect(Rect2(c - Vector2(size, 1), Vector2(size * 2, 2)), Color(col, alpha))
				canvas.draw_rect(Rect2(c - Vector2(1, size), Vector2(2, size * 2)), Color(1, 1, 1, alpha))
		"lightning", "frost":
			for side in [-1, 1]:
				var arc := PackedVector2Array()
				for i in range(1 + floori(10.0 * minf(t * 2.0, 1.0))):
					var x := 45.0 + roundf(5.0 * sin(i * 4.0 + (floorf(t * 10.0) if theme == "lightning" else 0.0)))
					var p := Vector2(x * side, 40 - 8 * i)
					arc.append(p)
					if theme == "frost" and i % 2 == 1:
						canvas.draw_line(p, p + Vector2(-7 * side, -6), Color(0.8, 1, 1, alpha), 3.0)
				if arc.size() > 1:
					canvas.draw_polyline(arc, Color(0.15, 0.63, 1, alpha), 6.0)
					canvas.draw_polyline(arc, Color(0.85, 1, 1, alpha), 2.0)
		"rainbow":
			for i in 6:
				canvas.draw_arc(Vector2(0, -33), 18.0 + i * 3.0, PI, TAU, 20,
						Color.from_hsv(0.8 - i * 0.15, 0.63, 1.0, alpha), 3.0)
		"lava", "dragon", "ghost":
			for i in 8:
				var p := Vector2(-35 + i * 10, -42.0 - t * (18 + i % 3 * 8))
				var col := Color("#beceff") if theme == "ghost" else Color("#ff982f")
				var size := 4.0
				if theme == "dragon":
					p.x = 8.0 + 30.0 * t + i * 2.0
					size = 9.0
				elif theme == "ghost":
					p.x += 7.0 * sin(TAU * t + i)
				canvas.draw_rect(Rect2(p.round(), Vector2(size, size)), Color(col, alpha))
