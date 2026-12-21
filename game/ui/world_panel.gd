## The world's own nine-slice panel behind the fight's "Block!" talk box and
## every enemy name (Terrence 2026-12-21: "world-appropriate tiles for these
## ui elements, nine slice so it can resize properly"). PixelLab drew one
## framed plate per world (art/ui/panels/<world>.png, 1 art px = 1 unit);
## the corners stay as drawn and the edges and middle repeat to any size.
## A world with no plate falls back to the old fiery box.
extends RefCounted

const RoundBox := preload("res://game/ui/round_box.gd")

## Where each world's plate lives, by world id.
const ART := {
	"lava_caves": "res://art/ui/panels/lava.png",
	"crystal_mines": "res://art/ui/panels/crystal.png",
	"bog": "res://art/ui/panels/bog.png",
	"mushroom_forest": "res://art/ui/panels/mushroom.png",
	"space": "res://art/ui/panels/space.png",
}

## How far in from each edge each plate's corners reach, in art px.
const MARGIN := {"lava_caves": 13, "crystal_mines": 14, "bog": 12, "mushroom_forest": 14, "space": 13}

static var _boxes := {}


## The plate for `world_id`, or null when the world has none.
static func style(world_id: String) -> StyleBoxTexture:
	if _boxes.has(world_id):
		return _boxes[world_id]
	var box: StyleBoxTexture = null
	var path: String = ART.get(world_id, "")
	if path != "" and ResourceLoader.exists(path):
		box = StyleBoxTexture.new()
		box.texture = load(path)
		box.set_texture_margin_all(MARGIN.get(world_id, 13))
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_boxes[world_id] = box
	return box


## Draws the plate over `r`. `k` is how many canvas units one art px takes
## (the crossing's half-size view draws everything at 2 so the frame keeps
## its size on screen). `t` and `radius` only feed the fiery fallback.
static func draw(ci: CanvasItem, r: Rect2, world_id: String, t := 0.0, radius := 12.0, k := 1.0) -> void:
	var box := style(world_id)
	if box == null:
		RoundBox.fire(ci, r, t, radius)
		return
	var pos := r.position.round()
	if is_equal_approx(k, 1.0):
		ci.draw_style_box(box, Rect2(pos, r.size.round()))
		return
	ci.draw_set_transform(pos, 0.0, Vector2(k, k))
	ci.draw_style_box(box, Rect2(Vector2.ZERO, (r.size / k).round()))
	ci.draw_set_transform(Vector2.ZERO)
