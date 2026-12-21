## Optional landing accents, also used on the shop cards. Each effect lives
## on the rim or above it, outside the 96 px die's countable pips.
extends RefCounted

const RoundBox := preload("res://game/ui/round_box.gd")
const Store := preload("res://logic/core/store.gd")

const THEMES := {
	"gold": "gold", "steel": "lightning", "sapphire": "frost", "emerald": "dragon",
	"night": "ghost", "lava": "lava", "galaxy": "galaxy",
	"electric": "electric", "void": "void", "diamond": "diamond", "bismuth": "bismuth",
}
const SOUNDS := {
	"gold": "coin", "lightning": "peg_mod", "frost": "gem", "dragon": "launch",
	"ghost": "whiff", "lava": "poof", "galaxy": "lantern",
	"electric": "peg_mod", "void": "whiff", "diamond": "gem", "bismuth": "reveal",
}
const DURATION := 0.65
static var _strips := {}


## Replace a drawn accent with eight transparent frames, all centred on the die:
## 1280 x 160 (160 px frames), or 640 x 80 saved 1:1 and drawn at 2x.
static func strip(theme: String) -> Texture2D:
	if not _strips.has(theme):
		var path := "res://art/dice/fx/" + theme + ".png"
		var sheet: Texture2D = load(path) if ResourceLoader.exists(path) else null
		var ok := sheet != null and sheet.get_size() in [Vector2(1280, 160), Vector2(640, 80)]
		_strips[theme] = sheet if ok else null
	return _strips[theme]


static func draw(canvas: CanvasItem, theme: String, t: float) -> void:
	if theme.is_empty() or t < 0.0 or t >= 1.0:
		return
	var tex := strip(theme)
	if tex != null:
		var fr := tex.get_height()
		canvas.draw_texture_rect_region(tex, Rect2(-80, -80, 160, 160),
				Rect2(floori(t * 8.0) * fr, 0, fr, fr))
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


## The skin's always-on look (store look "idle", Terrence 2026-12-21), drawn
## round a face-on 96 px die centred on 0 at time t (seconds). "aura" goes
## behind the die, the rest in front, always outside its countable pips.
static func idle_kind(skin_id: String) -> String:
	var it := Store.item(Store.catalog(), skin_id)
	if it.is_empty() or it.get("kind", "") != "dice":
		return ""
	return str(it["look"].get("idle", ""))


static func draw_idle_back(canvas: CanvasItem, kind: String, t: float) -> void:
	if kind != "aura":
		return
	# Void: a dark purple haze that breathes round the die, in 2 px steps.
	var breathe := 0.5 + 0.5 * sin(t * 2.2)
	# outside in: a violet rim so it reads on dark caves, then darker smoke
	var cols := [Color(0.5, 0.22, 0.85, 0.3), Color(0.3, 0.08, 0.55, 0.45), Color(0.14, 0.02, 0.26, 0.6), Color(0.05, 0.0, 0.1, 0.7)]
	for k in 4:
		var grow := 18.0 - k * 4.0 + roundf(breathe * 2.0) * 2.0
		var col: Color = cols[k]
		col.a *= 0.75 + 0.25 * breathe
		RoundBox.fill(canvas, Rect2(Vector2(-48 - grow, -48 - grow), Vector2(96 + grow * 2, 96 + grow * 2)), col, 14.0 + grow)
	# motes drifting in toward the die
	for i in 10:
		var ph := fposmod(t * 0.35 + i * 0.1, 1.0)
		var a := i * 2.4 + t * 0.5
		var r := 74.0 - 20.0 * ph
		var p := (Vector2(cos(a), sin(a)) * r / 2.0).round() * 2.0
		canvas.draw_rect(Rect2(p, Vector2(4, 4)), Color(0.72, 0.5, 1.0, sin(ph * PI) * 0.8))


static func draw_idle_front(canvas: CanvasItem, kind: String, t: float) -> void:
	match kind:
		"glints", "sheen":
			# Diamond and Bismuth: a little star glints on a corner now and then.
			var corners := [Vector2(-38, -38), Vector2(38, -34), Vector2(36, 38), Vector2(-36, 36)]
			var slot := floori(t / 0.9)
			var ph := fposmod(t, 0.9) / 0.9
			if ph < 0.5:
				var c: Vector2 = corners[posmod(slot * 3, 4)]
				var arm := roundf(sin(ph * 2.0 * PI) * 5.0) * 2.0
				var hue := fposmod(t * 0.23, 1.0)
				var tip := Color(0.75, 0.92, 1.0) if kind == "glints" else Color.from_hsv(hue, 0.55, 1.0)
				canvas.draw_rect(Rect2(c + Vector2(-arm, -1), Vector2(arm * 2, 2)), tip)
				canvas.draw_rect(Rect2(c + Vector2(-1, -arm), Vector2(2, arm * 2)), tip)
				canvas.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
		"sparks":
			# Electric: a short spark jumps off the rim every so often.
			var slot := floori(t / 0.7)
			if fposmod(t, 0.7) < 0.16:
				var side := posmod(slot * 7, 4)
				var along := float(posmod(slot * 37, 60) - 30)
				var base: Vector2 = [Vector2(along, -48), Vector2(48, along), Vector2(along, 48), Vector2(-48, along)][side]
				var out: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][side]
				var across := Vector2(out.y, out.x)
				var pts := PackedVector2Array([base])
				for k in 3:
					pts.append(base + out * (6.0 + k * 6.0) + across * (6.0 if k % 2 == 0 else -4.0))
				canvas.draw_polyline(pts, Color(0.16, 0.67, 1.0), 6.0)
				canvas.draw_polyline(pts, Color(0.92, 1.0, 1.0), 2.0)
