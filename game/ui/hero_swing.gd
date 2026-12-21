## Full-body weapon attacks (2026-12-21, Terrence: "a full total attack swing
## of the sword, have the turtle not just swing his arm, but a full keyframed
## animation"). PixelLab animate-with-text frames from a key pose of the hero
## gripping the weapon. Where a hero+weapon has one, the fight draws these
## frames 1:1 in place of the hero sprite and its held weapon: frame 0 while
## waiting, the whole strip on an attack. content/hero_swings.json lists them.
extends RefCounted

const PATH := "res://content/hero_swings.json"

static var _data := {}
static var _tex := {}


static func entry(hero: String, weapon: String) -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			_data = d.get("swings", {}) if d is Dictionary else {}
	return _data.get(hero, {}).get(weapon, {})


static func has(hero: String, weapon: String) -> bool:
	return not entry(hero, weapon).is_empty()


static func frame(hero: String, weapon: String, i: int) -> Texture2D:
	var e := entry(hero, weapon)
	var key := "%s/%s/%d" % [hero, weapon, i]
	if not _tex.has(key):
		_tex[key] = load(str(e["dir"]) + "%02d.png" % clampi(i, 0, int(e["frames"]) - 1))
	return _tex[key]


## The frame `since` seconds into an attack (frame 0 before and after).
static func index_at(hero: String, weapon: String, since: float) -> int:
	var e := entry(hero, weapon)
	if since < 0.0:
		return 0
	var i := int(since * float(e["fps"]))
	return i if i < int(e["frames"]) else 0


## Draw frame i so its anchor sits on the hero sprite's feet and body middle.
## rect = where the plain hero sprite would be drawn this frame.
static func draw(ci: CanvasItem, hero: String, weapon: String, i: int, rect: Rect2, tint: Color) -> void:
	var e := entry(hero, weapon)
	var tex := frame(hero, weapon, i)
	var anchor := Vector2(e["anchor"][0], e["anchor"][1])
	var at := Vector2(rect.position.x + float(e["body_x"]), rect.end.y) - anchor
	ci.draw_texture(tex, at.round(), tint)
