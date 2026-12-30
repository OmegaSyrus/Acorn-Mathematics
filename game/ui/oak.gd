## The oak panel kit (Terrence 2026-12-30: "every rendered curve or circle or
## shield or effect needs to be a proper asset", buttons are PixelLab
## panels). All art is PixelLab, in art/ui/kit/, one art pixel = one unit,
## drawn at whole units and never scaled. Notes: art/ui/kit/README.md.
##
##   panel()  the oak rim round a painted middle, for buttons and cards
##   plank()  the small wooden button that sits inside a card (Buy, Use)
##   icon()   a check, arrow, padlock, book or acorn
##
## Keep pictures and words inside inner(): the rim is about 12 units wide.
extends RefCounted

const DIR := "res://art/ui/kit/"
const FRAME := preload(DIR + "panel-frame.png")
const FILL := preload(DIR + "panel-fill.png")
const PLANK := preload(DIR + "plank.png")
const PLANK_GREY := preload(DIR + "plank-grey.png")
const ICONS := {
	"check": preload(DIR + "check.png"),
	"back": preload(DIR + "arrow-back.png"),
	"next": preload(DIR + "arrow-right.png"),
	"down": preload(DIR + "arrow-down.png"),
	"padlock": preload(DIR + "padlock.png"),
	"book": preload(DIR + "book.png"),
	"acorn": preload(DIR + "acorn.png"),
}
## The rim's width on each side (left, top, right, bottom).
const RIM := [11.0, 12.0, 12.0, 13.0]
const PANEL_MARGIN := 18.0
const PLANK_MARGIN := 14.0

static var _boxes := {}


static func _box(tex: Texture2D, margin: float) -> StyleBoxTexture:
	if not _boxes.has(tex):
		var b := StyleBoxTexture.new()
		b.texture = tex
		b.set_texture_margin_all(margin)
		# repeat the wood, never stretch it: every pixel stays square
		b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_boxes[tex] = b
	return _boxes[tex]


static func _whole(r: Rect2) -> Rect2:
	return Rect2(r.position.round(), r.size.round())


## An oak-rimmed panel with its middle painted `col`.
static func panel(ci: CanvasItem, r: Rect2, col: Color) -> void:
	r = _whole(r)
	# the style box keeps no colour per draw, so each colour has its own
	var key := "fill:" + col.to_html()
	if not _boxes.has(key):
		var b: StyleBoxTexture = _box(FILL, PANEL_MARGIN).duplicate()
		b.modulate_color = col
		_boxes[key] = b
	ci.draw_style_box(_boxes[key], r)
	ci.draw_style_box(_box(FRAME, PANEL_MARGIN), r)


## The room inside a panel's rim, `pad` units clear of it.
static func inner(r: Rect2, pad := 0.0) -> Rect2:
	return Rect2(r.position + Vector2(RIM[0] + pad, RIM[1] + pad),
			r.size - Vector2(RIM[0] + RIM[2] + pad * 2.0, RIM[1] + RIM[3] + pad * 2.0))


## A small plank button. No colour: the leaf green of the art.
static func plank(ci: CanvasItem, r: Rect2, col := Color.TRANSPARENT) -> void:
	r = _whole(r)
	if col.a == 0.0:
		ci.draw_style_box(_box(PLANK, PLANK_MARGIN), r)
		return
	var key := "plank:" + col.to_html()
	if not _boxes.has(key):
		var b: StyleBoxTexture = _box(PLANK_GREY, PLANK_MARGIN).duplicate()
		b.modulate_color = col
		_boxes[key] = b
	ci.draw_style_box(_boxes[key], r)


static func icon_size(id: String) -> Vector2:
	return ICONS[id].get_size()


## An icon centered on `c`; `flip_h` and `flip_v` mirror it.
static func icon(ci: CanvasItem, id: String, c: Vector2, flip_h := false, flip_v := false, tint := Color.WHITE) -> void:
	var tex: Texture2D = ICONS[id]
	var size := tex.get_size()
	var at := (c - size / 2.0).round()
	# a negative size mirrors the picture in the same place
	ci.draw_texture_rect(tex, Rect2(at, Vector2(-size.x if flip_h else size.x, -size.y if flip_v else size.y)), false, tint)
