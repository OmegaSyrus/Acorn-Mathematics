## Dice skins from the store, drawn in code (no art): each skin's six
## 96 px faces, built once in chunky 2 px pixels to sit beside the pixel art,
## with the pips exactly where the art has them (DieView counts taps there).
## Styles: plain, metal (brushed steel), gold (shine stripes), gem (facets), lava, galaxy,
## and art: a 96 px PixelLab face texture (look.art, art/dice/) under the
## same code-drawn pips, built at 1 px so the texture keeps its detail.
## The die taken away (subtract) is always red: it keeps the skin's style
## but uses the catalog's subtract_look colours, so "red = take away" holds
## whatever the skin. The classic skin is the original face art.
extends RefCounted

const Store := preload("res://logic/core/store.gd")

const ART := "res://art/lava/"
const SIZE := 96
const PX := 2
const RADIUS := 12.0
const EDGE := Color(0.1, 0.06, 0.12)  # the face art's outline
const PIP_R := 8.0
## Pip centers in the 96 px frame (same as DieView.ART_PIPS, plus 48).
const PIPS := {
	1: [Vector2(48, 48)],
	2: [Vector2(69, 27), Vector2(27, 69)],
	3: [Vector2(69, 27), Vector2(48, 48), Vector2(27, 69)],
	4: [Vector2(27, 27), Vector2(69, 27), Vector2(27, 69), Vector2(69, 69)],
	5: [Vector2(27, 27), Vector2(69, 27), Vector2(48, 48), Vector2(27, 69), Vector2(69, 69)],
	6: [Vector2(27, 27), Vector2(27, 48), Vector2(27, 69), Vector2(69, 27), Vector2(69, 48), Vector2(69, 69)],
}

static var _cache := {}
# Consecutive faces share the same material. Keep just the most recent
# unmarked image, separate from the finished textures in _cache.
static var _base_key := []
static var _base_image: Image
static var _base_has_art := false


## The face texture for value 1..6 of a skin; slip = the red subtract die.
static func face(skin_id: String, value: int, slip := false, hue_step := 0) -> Texture2D:
	# Six cached pastel variants. Even Rainbow keeps red for subtraction only.
	var hue := posmod(hue_step, 6) if skin_id == "rainbow" and not slip else 0
	var key := "%s:%d:%s:%d" % [skin_id, value, slip, hue]
	if _cache.has(key):
		return _cache[key]
	var it := Store.item(Store.catalog(), skin_id)
	var tex: Texture2D
	if it.is_empty() or it["kind"] != "dice" or skin_id == "classic":
		tex = load(ART + "die-%s-%d.png" % ["red" if slip else "wood", value])
	else:
		var look: Dictionary = it["look"]
		if hue > 0:
			look = look.duplicate()
			look["face"] = ["", "#ffd67e", "#f4f989", "#88ffc2", "#81eaff", "#c0adff"][hue]
			look["shade"] = Color(look["face"]).darkened(0.35).to_html()
		if slip and (skin_id in ["lava", "galaxy"] or look["style"] == "art"):
			look = look.duplicate()
			look["style"] = "plain"
		tex = ImageTexture.create_from_image(_build(look, value, slip))
	_cache[key] = tex
	return tex


## The Level 2 ramp sheet's dice (Terrence 2026-12-14): a plain white face
## with green pips (added), red pips (taken away) or black pips (the result
## after the "="), the same whatever skin is equipped so the colours mean
## the same thing every time.
const PIP_LOOKS := {
	"green": "#1f9e3a",
	"red": "#d42a1c",
	"black": "#141014",
}


static func pip_face(pips: String, value: int) -> Texture2D:
	var key := "pips:%s:%d" % [pips, value]
	if _cache.has(key):
		return _cache[key]
	var look := {"style": "plain", "face": "#f6f2e6", "shade": "#c9bfa6", "pip": PIP_LOOKS.get(pips, "#141014")}
	var tex := ImageTexture.create_from_image(_build(look, value, false))
	_cache[key] = tex
	return tex


static func _build(look: Dictionary, value: int, slip: bool) -> Image:
	var style: String = look["style"]
	var face := Color(look["face"])
	var shade := Color(look["shade"])
	var pip := Color(look["pip"])
	if slip:
		var red: Dictionary = Store.catalog().get("subtract_look", {"face": "#d0321e", "shade": "#7e1408", "pip": "#ffffff"})
		face = Color(red["face"])
		shade = Color(red["shade"])
		pip = Color(red["pip"])
	var light_pips := pip.get_luminance() > 0.5
	var ring := shade.darkened(0.45)
	if look.has("ring"):
		ring = Color(look["ring"])
	var art := str(look.get("art", "")) if style == "art" and not slip else ""
	var key := [style, face, shade, art]
	if key != _base_key:
		var tex := _art_image(art) if art != "" else null
		_base_image = _blank_face(style, face, shade, tex)
		_base_has_art = tex != null
		_base_key = key
	var img := _base_image.duplicate() as Image
	var gleam := pip if light_pips else pip.lightened(0.35)
	# All pip centres are well inside the rim. Only visit the 2px cells
	# around each dot, including its optional one-cell outline.
	var reach := int(PIP_R) + PX
	for centre: Vector2 in PIPS[value]:
		var x0 := floori((centre.x - reach) / PX) * PX
		var y0 := floori((centre.y - reach) / PX) * PX
		for y in range(y0, int(centre.y) + reach, PX):
			for x in range(x0, int(centre.x) + reach, PX):
				var delta := Vector2(x + PX * 0.5, y + PX * 0.5) - centre
				var d := delta.length()
				if d <= PIP_R:
					var shine := delta.x < -2.5 and delta.y < -2.5 and d > 3.0
					img.fill_rect(Rect2i(x, y, PX, PX), gleam if shine else pip)
				elif d <= reach and (light_pips or _base_has_art):
					img.fill_rect(Rect2i(x, y, PX, PX), ring)
	return img


static func _blank_face(style: String, face: Color, shade: Color, tex: Image) -> Image:
	var px := 1 if tex != null else PX
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var n := SIZE / px
	for cy in n:
		for cx in n:
			# edge and pips stay on the chunky 2 px grid; only a texture is 1 px
			var p := Vector2((floorf(cx * px / float(PX)) + 0.5) * PX, (floorf(cy * px / float(PX)) + 0.5) * PX)
			if not _inside(p, 0.0):
				continue
			var col := EDGE
			if _inside(p, PX * 1.0):
				if tex != null:
					col = tex.get_pixel(cx, cy)
				else:
					col = _material(style, face, shade, p / SIZE, cx, cy)
			img.fill_rect(Rect2i(cx * px, cy * px, px, px), col)
	return img


## A skin's 96 px face texture as an RGBA8 image, or null when missing.
static func _art_image(path: String) -> Image:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	var img: Image = t.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != SIZE or img.get_height() != SIZE:
		return null
	return img


## The face colour at uv (0..1 across the 96 px face) for a style.
static func _material(style: String, face: Color, shade: Color, uv: Vector2, cx: int, cy: int) -> Color:
	var bottom := uv.y > 0.86
	match style:
		"lava":
			var seam := absf(sin(uv.x * 8.0 + sin(uv.y * 15.0) * 0.6))
			if seam < 0.15:
				return Color("#ffb441") if seam < 0.08 else Color("#df5323")
			return shade.lerp(face, seam)
		"galaxy":
			var band := absf(uv.x + uv.y + sin(uv.x * 8.0) * 0.1 - 1.0)
			if (cx * 17 + cy * 31) % 71 == 0:
				return Color("#86a6ed")
			return shade.lerp(face, clampf(1.15 - band * 2.0, 0.0, 1.0))
		"metal":
			var col := face.lerp(shade, clampf(uv.y * 0.75, 0.0, 1.0))
			# brushed streaks, row by row
			var streak := float((cy * 7 + (cy >> 1) * 3) % 5) / 5.0
			col = col.lightened(0.06 * streak) if cy % 2 == 0 else col.darkened(0.04 * streak)
			# a soft diagonal glint
			var g := absf(uv.x + uv.y - 0.7)
			if g < 0.06:
				col = col.lightened(0.35)
			elif g < 0.11:
				col = col.lightened(0.15)
			# rivets in the corners
			for r in [Vector2(0.12, 0.12), Vector2(0.88, 0.12), Vector2(0.12, 0.88), Vector2(0.88, 0.88)]:
				if uv.distance_to(r) < 0.03:
					col = shade.darkened(0.3)
			if bottom:
				col = col.darkened(0.25)
			return col
		"gold":
			var t := (uv.x + uv.y) / 2.0
			var col := face.lightened(0.4).lerp(face, clampf(t * 2.0, 0.0, 1.0))
			if t > 0.5:
				col = face.lerp(shade, clampf((t - 0.5) * 2.2, 0.0, 1.0))
			var d := uv.x - uv.y
			if absf(d + 0.25) < 0.05 or absf(d + 0.05) < 0.02:
				col = col.lightened(0.5)
			if bottom:
				col = col.darkened(0.2)
			return col
		"gem":
			var u := uv.x - 0.5
			var v := uv.y - 0.5
			var col := face.lightened(0.12)  # the table in the middle
			if maxf(absf(u), absf(v)) > 0.22:
				if absf(v) >= absf(u):
					col = face.lightened(0.38) if v < 0.0 else shade
				else:
					col = face if u < 0.0 else face.lerp(shade, 0.55)
			# facet edges
			if absf(absf(u) - absf(v)) < 0.02 and maxf(absf(u), absf(v)) > 0.22:
				col = col.lightened(0.2)
			# sparkles
			if (cx == 10 and cy == 9) or (cx == 11 and cy == 10) or (cx == 9 and cy == 10) or (cx == 10 and cy == 11) \
					or (cx == 36 and cy == 33):
				col = Color(1, 1, 1)
			return col
	# plain: the original's look, a lit top edge and a shaded bottom band
	var col := face
	if uv.y < 0.06:
		col = face.lightened(0.3)
	elif bottom:
		col = shade
	elif uv.x > 0.92:
		col = face.lerp(shade, 0.5)
	return col


static func _inside(p: Vector2, inset: float) -> bool:
	var lo := inset
	var hi := SIZE - inset
	var r := maxf(RADIUS - inset, 1.0)
	var cx := clampf(p.x, lo + r, hi - r)
	var cy := clampf(p.y, lo + r, hi - r)
	return p.x >= lo and p.x <= hi and p.y >= lo and p.y <= hi and Vector2(p.x - cx, p.y - cy).length() <= r


## Each dice skin's own ROLL badge (Terrence 2026-12-21: "each dice purchase
## should get its own ROLL badge on top of the dice faces"): PixelLab art at
## art/dice/roll/<skin>.png, about 96x50 on the 1 art px = 1 unit grid. The
## shop card draws it 1:1, the waiting dice tray at 2:1 (whole steps only, so
## its pixels stay square). A skin with no badge of its own uses White's.
const ROLL_DIR := "res://art/dice/roll/"


static func roll_badge(skin_id: String) -> Texture2D:
	var key := "roll:" + skin_id
	if _cache.has(key):
		return _cache[key]
	var path := ROLL_DIR + skin_id + ".png"
	if not ResourceLoader.exists(path):
		path = ROLL_DIR + "classic.png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[key] = tex
	return tex


## The badge centred on c at a whole-number scale, its pixels on the grid.
static func draw_roll_badge(ci: CanvasItem, skin_id: String, c: Vector2, scale := 1, modulate := Color.WHITE) -> void:
	var tex := roll_badge(skin_id)
	if tex == null:
		return
	var size := tex.get_size() * float(scale)
	ci.draw_texture_rect(tex, Rect2((c - size / 2.0).round(), size), false, modulate)
