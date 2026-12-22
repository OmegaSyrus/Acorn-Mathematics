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
##
## The bow's shot is longer (2026-12-22, Terrence: "the character draws the
## bow then releases ... let the shot play longer than the other animations";
## tools/art/bow_draw.py). Its attack clip also has
##   order    which frame each step shows, so a pose can be held
##   release  the step on which the string is let go and the arrow leaves
##   load     the steps that put an arrow on the string; the last one stays
##            while the child works out where to shoot
##   shot     the arrow's middle on that step, in the frame's own pixels
extends RefCounted

const Look := preload("res://game/ui/look.gd")
const ContentPack := preload("res://game/content_pack.gd")
const Store := preload("res://logic/core/store.gd")
const WeaponArt := preload("res://game/ui/weapon_art.gd")

const PATH := "res://content/hero_swings.json"
const KINDS := ["attack", "hit"]

static var _data := {}
static var _loadout := ""
static var _tex := {}
static var _keep := {}


static func entry(hero: String, weapon: String) -> Dictionary:
	# the clips are drawings of the shipped hero with the shipped weapon
	if ContentPack.has_image("character", Look.hero_id) or ContentPack.has_image("weapon", weapon):
		return {}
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
	# Keep the equipped clips warm between fights. Switching hero, paint or
	# weapon drops the old set instead of accumulating every player's frames.
	var loadout := hero + "/" + weapon + "/" + Look.hero_id
	if _loadout != loadout:
		_tex.clear()
		_loadout = loadout
	var key := kind + str(i)
	if not _tex.has(key):
		var it := Store.item(Store.catalog(), Look.hero_id)
		var paint: Dictionary = it.get("paint", {}) if not it.is_empty() else {}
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
			_add_colours(set, tex)
		if weapon == "bow":
			# the clip has an arrow and a string in it too
			_add_colours(set, WeaponArt.ARROW_TEX)
			set[WeaponArt.BOW_STRING.to_rgba32()] = true
		_keep[weapon] = set
	return _keep[weapon]


static func _add_colours(set: Dictionary, tex: Texture2D) -> void:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a8 == 255:
				set[c.to_rgba32()] = true


## How many steps a clip plays: its frames, or its order of frames.
static func _steps(c: Dictionary) -> int:
	return (c["order"] as Array).size() if c.has("order") else int(c.get("frames", 0))


## Which frame to draw: [kind, index]. The hit clip wins while it plays,
## then the attack clip, else the ready stance: attack frame 0, or the
## clip's "load" steps since the bow was loaded (below 0: it isn't).
static func pick(hero: String, weapon: String, since_attack: float, since_hit: float, since_load := -1.0) -> Array:
	for k in [["hit", since_hit], ["attack", since_attack]]:
		var c := clip(hero, weapon, k[0])
		if c.is_empty() or k[1] < 0.0:
			continue
		var i := int(k[1] * float(c.get("fps", 12)))
		if i < _steps(c):
			return [k[0], int(c["order"][i]) if c.has("order") else i]
	var a := clip(hero, weapon, "attack")
	if since_load >= 0.0 and a.has("load"):
		var steps: Array = a["load"]
		return ["attack", int(steps[mini(int(since_load * float(a["fps"])), steps.size() - 1)])]
	return ["attack", 0]


## Seconds a clip takes, 0 when there is none.
static func length(hero: String, weapon: String, kind: String) -> float:
	var c := clip(hero, weapon, kind)
	return 0.0 if c.is_empty() else float(_steps(c)) / float(c.get("fps", 12))


## Seconds from the start of the attack until the shot leaves the hand; 0
## for a clip that doesn't say.
static func release(hero: String, weapon: String) -> float:
	var c := clip(hero, weapon, "attack")
	return float(c.get("release", 0)) / float(c.get("fps", 12))


## Where the shot leaves from, measured from the middle of the plain hero
## sprite's feet (art_w wide); `otherwise` for a clip that doesn't say.
static func shot_from(hero: String, weapon: String, art_w: float, otherwise: Vector2) -> Vector2:
	var e := entry(hero, weapon)
	var c := clip(hero, weapon, "attack")
	if not c.has("shot"):
		return otherwise
	return Vector2(float(c["shot"][0]) - float(e["anchor"][0]) + float(e["body_x"]) - art_w / 2.0,
			float(c["shot"][1]) - float(e["anchor"][1]))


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
