## World frames (Terrence 2026-12-21): the "Block!" talk box and the enemy's
## name box wear a pixel-art frame from their world, made in PixelLab, in
## place of the code-drawn fire box. Each frame is a nine-slice: the corners
## stay 1:1, the edges and the middle tile, so the frame fits any width and
## height and the pixels stay square.
##
## A box's rect is where the text sits. The frame's border hangs `out`
## units outside the rect (its outer trim and corner ornaments), so the
## boxes keep their old size and place on screen.
extends RefCounted

## Per world: the art, its slice margins [left, top, right, bottom] in art
## pixels, and how much of that border hangs outside the box. The frame's
## middle is see-through; the world's own textured fill (PixelLab, Terrence
## 2026-12-23: the flat dark middle read as "flat") is tiled under it, inside
## `hole` (the border's inner edge, in art pixels from each side).
## Fills are drawn 2:1 like the backdrops.
const FRAMES := {
	"lava_caves": {"path": "res://art/ui/frames/frame-lava.png", "margin": [26, 25, 26, 25], "out": 12,
			"fill": "res://art/ui/frames/fill-lava.png", "hole": [20, 18, 20, 19]},
	"crystal_mines": {"path": "res://art/ui/frames/frame-crystal.png", "margin": [32, 32, 32, 32], "out": 10,
			"fill": "res://art/ui/frames/fill-crystal.png", "hole": [19, 16, 19, 17]},
	"bog": {"path": "res://art/ui/frames/frame-bog.png", "margin": [24, 20, 24, 18], "out": 8,
			"fill": "res://art/ui/frames/fill-bog.png", "hole": [8, 10, 10, 7]},
	"mushroom_forest": {"path": "res://art/ui/frames/frame-mushroom.png", "margin": [34, 30, 34, 30], "out": 16,
			"fill": "res://art/ui/frames/fill-mushroom.png", "hole": [25, 23, 23, 22]},
	"space": {"path": "res://art/ui/frames/frame-space.png", "margin": [26, 26, 26, 26], "out": 10,
			"fill": "res://art/ui/frames/fill-space.png", "hole": [14, 14, 15, 15]},
}

static var _tex := {}


static func has_frame(world_id: String) -> bool:
	return FRAMES.has(world_id)


## How far the frame's border hangs outside the box (0 for no frame).
static func overhang(world_id: String, s := 1.0) -> float:
	if not FRAMES.has(world_id):
		return 0.0
	return float(FRAMES[world_id]["out"]) * s


## The least height a box needs so the frame's top and bottom corners meet
## without squashing (0 for a world with no frame).
static func min_height(world_id: String, s := 1.0) -> float:
	if not FRAMES.has(world_id):
		return 0.0
	var f: Dictionary = FRAMES[world_id]
	return (float(f["margin"][1] + f["margin"][3]) - 2.0 * float(f["out"])) * s


## The least width, likewise for the left and right corners.
static func min_width(world_id: String, s := 1.0) -> float:
	if not FRAMES.has(world_id):
		return 0.0
	var f: Dictionary = FRAMES[world_id]
	return (float(f["margin"][0] + f["margin"][2]) - 2.0 * float(f["out"])) * s


## Draws `world_id`'s frame around `r`. `s` scales the art (the half-size
## crossing passes 1/zoom so the frame keeps its size on screen). `fill`
## is the middle's opacity: below 1 the world shows through it, like the
## crossing's see-through dice and talk boxes. False when the world has no
## frame, so the caller can draw its old box.
static func draw(ci: CanvasItem, r: Rect2, world_id: String, s := 1.0, fill := 1.0) -> bool:
	if not FRAMES.has(world_id):
		return false
	var f: Dictionary = FRAMES[world_id]
	if not _tex.has(world_id):
		_tex[world_id] = load(f["path"])
	var tex: Texture2D = _tex[world_id]
	if tex == null:
		return false
	var m: Array = f["margin"]
	var o := float(f["out"]) * s
	var box := r.grow(o)
	var ml := float(m[0]) * s
	var mt := float(m[1]) * s
	var mr := float(m[2]) * s
	var mb := float(m[3]) * s
	# never let the corners overlap on a very small box
	var kx := minf(1.0, box.size.x / (ml + mr + 1.0))
	var ky := minf(1.0, box.size.y / (mt + mb + 1.0))
	ml *= kx
	mr *= kx
	mt *= ky
	mb *= ky
	if fill > 0.0 and f.has("fill"):
		var key: String = world_id + ":fill"
		if not _tex.has(key):
			_tex[key] = load(f["fill"])
		var ft: Texture2D = _tex[key]
		if ft != null:
			var h: Array = f["hole"]
			var inner := Rect2(box.position + Vector2(float(h[0]) * s * kx, float(h[1]) * s * ky),
					box.size - Vector2(float(h[0] + h[2]) * s * kx, float(h[1] + h[3]) * s * ky))
			if inner.size.x > 0.0 and inner.size.y > 0.0:
				_tile(ci, ft, Rect2(Vector2.ZERO, ft.get_size()), inner, 2.0 * s, true, true, Color(1, 1, 1, fill))
	var ts := tex.get_size()
	# source columns and rows of the nine pieces (art pixels)
	var sx: Array[float] = [0.0, float(m[0]), ts.x - float(m[2]), ts.x]
	var sy: Array[float] = [0.0, float(m[1]), ts.y - float(m[3]), ts.y]
	# where they land
	var dx: Array[float] = [box.position.x, box.position.x + ml, box.end.x - mr, box.end.x]
	var dy: Array[float] = [box.position.y, box.position.y + mt, box.end.y - mb, box.end.y]
	for j in 3:
		for i in 3:
			var src := Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			if i == 1 and j == 1 and fill <= 0.0:
				continue
			if i == 1 or j == 1:
				var tint := Color(1, 1, 1, fill) if i == 1 and j == 1 else Color.WHITE
				_tile(ci, tex, src, dst, s, i == 1, j == 1, tint)
			else:
				ci.draw_texture_rect_region(tex, dst, src)
	return true


## Repeats `src` across `dst` along the stretching axes at scale `s`; the
## last copy is cut short so it never squashes.
static func _tile(ci: CanvasItem, tex: Texture2D, src: Rect2, dst: Rect2, s: float, along_x: bool, along_y: bool, tint := Color.WHITE) -> void:
	var step_x := src.size.x * s if along_x else dst.size.x
	var step_y := src.size.y * s if along_y else dst.size.y
	var y := dst.position.y
	while y < dst.end.y - 0.01:
		var h := minf(step_y, dst.end.y - y)
		var x := dst.position.x
		while x < dst.end.x - 0.01:
			var w := minf(step_x, dst.end.x - x)
			var part := Rect2(src.position, Vector2(
					src.size.x * (w / step_x) if along_x else src.size.x,
					src.size.y * (h / step_y) if along_y else src.size.y))
			ci.draw_texture_rect_region(tex, Rect2(x, y, w, h), part, tint)
			x += w
		y += h
