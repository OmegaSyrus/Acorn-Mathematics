## Full-body hero clips (2026-12-21, Terrence: "a full total attack swing of
## the sword, have the turtle not just swing his arm, but a full keyframed
## animation", then "with an attack and a response ... every weapon and
## character"). PixelLab animate-with-text frames made from a key pose of the
## hero gripping the weapon (tools/art/hero_clips.py). Where a hero+weapon has
## clips, the fight draws them 1:1 in place of the hero sprite and its held
## weapon: attack frame 0 while waiting, the attack strip on a bash or shot,
## the hit strip when a blow lands (with the fight's own knockback). Heroes
## and weapons without clips keep the held weapon and the code swing.
## content/hero_swings.json lists them by hero art name, then weapon.
extends RefCounted

const Look := preload("res://game/ui/look.gd")
const Store := preload("res://logic/core/store.gd")
const WeaponArt := preload("res://game/ui/weapon_art.gd")

const PATH := "res://content/hero_swings.json"
const KINDS := ["attack", "hit"]

static var _data := {}
static var _tex := {}
static var _keep := {}


static func entry(hero: String, weapon: String) -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			_data = d.get("swings", {}) if d is Dictionary else {}
	var e = _data.get(hero, {}).get(weapon, {})
	return e if e is Dictionary else {}


static func has(hero: String, weapon: String) -> bool:
	return not entry(hero, weapon).is_empty()


## {frames, fps} of one clip, or {} when the hero+weapon has no such clip.
static func clip(hero: String, weapon: String, kind: String) -> Dictionary:
	var c = entry(hero, weapon).get(kind, {})
	return c if c is Dictionary else {}


static func path(hero: String, weapon: String, kind: String, i: int) -> String:
	return str(entry(hero, weapon)["dir"]) + "%s_%02d.png" % [kind, i]


## Frame i of a clip, painted like the hero (Bolt's colours) with the
## weapon's own colours left alone.
static func frame(hero: String, weapon: String, kind: String, i: int) -> Texture2D:
	var c := clip(hero, weapon, kind)
	i = clampi(i, 0, int(c.get("frames", 1)) - 1)
	var it := Store.item(Store.catalog(), Look.hero_id)
	var paint: Dictionary = it.get("paint", {}) if not it.is_empty() else {}
	var key := "%s/%s/%s/%d/%s" % [hero, weapon, kind, i, Look.hero_id if not paint.is_empty() else ""]
	if not _tex.has(key):
		var tex: Texture2D = load(path(hero, weapon, kind, i))
		if tex != null and not paint.is_empty():
			tex = Look.painted(tex, paint, weapon_colours(weapon))
		_tex[key] = tex
	return _tex[key]


## Every colour in the weapon's own art, so painting the hero skips them.
static func weapon_colours(weapon: String) -> Dictionary:
	if not _keep.has(weapon):
		var set := {}
		var tex := WeaponArt.texture("shield" if weapon == "basic_shield" else weapon)
		if tex != null:
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a8 == 255:
						set[c.to_rgba32()] = true
		_keep[weapon] = set
	return _keep[weapon]


## Which frame to draw: [kind, index]. The hit clip wins while it plays,
## then the attack clip, else attack frame 0 (the ready stance).
static func pick(hero: String, weapon: String, since_attack: float, since_hit: float) -> Array:
	for k in [["hit", since_hit], ["attack", since_attack]]:
		var c := clip(hero, weapon, k[0])
		if c.is_empty() or k[1] < 0.0:
			continue
		var i := int(k[1] * float(c.get("fps", 12)))
		if i < int(c.get("frames", 0)):
			return [k[0], i]
	return ["attack", 0]


## Seconds a clip takes, 0 when there is none.
static func length(hero: String, weapon: String, kind: String) -> float:
	var c := clip(hero, weapon, kind)
	return 0.0 if c.is_empty() else float(c.get("frames", 0)) / float(c.get("fps", 12))


## Draw a frame so its anchor (feet, body middle) sits on the hero sprite's.
## rect = where the plain hero sprite would be drawn this frame.
static func draw(ci: CanvasItem, hero: String, weapon: String, kind: String, i: int, rect: Rect2, tint: Color) -> void:
	var e := entry(hero, weapon)
	var tex := frame(hero, weapon, kind, i)
	if tex == null:
		return
	var anchor := Vector2(e["anchor"][0], e["anchor"][1])
	var at := Vector2(rect.position.x + float(e["body_x"]), rect.end.y) - anchor
	ci.draw_texture(tex, at.round(), tint)
