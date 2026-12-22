extends "res://tests/support/test_case.gd"
## Character art house rules (docs/character-art.md, 2026-12-21): every hero
## in the shop is drawn in the shared pose with a measured grip hand, every
## weapon can be held, and no hero or monster sprite has half-see-through
## pixels or is too big or small for the one pixel grid.

const Store := preload("res://logic/core/store.gd")
const Rig := preload("res://game/ui/rig.gd")
const WorldTheme := preload("res://game/ui/world_theme.gd")

## Hero bodies are 104..120 art px tall (the shared pose; docs/character-art.md).
const HERO_MIN_H := 100
const HERO_MAX_H := 120


func _img(path: String) -> Image:
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _semi(img: Image) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var a := img.get_pixel(x, y).a8
			if a > 0 and a < 255:
				n += 1
	return n


func _hero_arts() -> Dictionary:
	var arts := {}
	for it in Store.catalog().get("items", []):
		if str(it.get("kind", "")) == "hero":
			arts[str(it["art"])] = str(it["id"])
	return arts


func test_every_hero_has_a_grip_on_its_hand() -> bool:
	for art in _hero_arts():
		var key := str(art).get_file().get_basename()
		check(Rig.rigs().has(key), "%s has a rig in content/rigs.json" % key)
		var img := _img(art)
		check(img != null, art + " loads")
		if img == null or not Rig.rigs().has(key):
			continue
		var g := Rig.grip(_hero_arts()[art], Vector2(img.get_size()))
		check(g.x >= 0 and g.y >= 0 and g.x < img.get_width() and g.y < img.get_height(), "%s grip %s is inside the sprite" % [key, g])
		# the hand itself: some opaque pixel within 4 px of the grip
		var hit := false
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var p := Vector2i(g) + Vector2i(dx, dy)
				if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() and img.get_pixelv(p).a8 == 255:
					hit = true
		check(hit, "%s grip %s lands on the hand" % [key, g])
		# the grip hand reaches forward: right half of the sprite, middle band
		check(g.x > img.get_width() * 0.6, "%s holds the weapon in front (x %d of %d)" % [key, g.x, img.get_width()])
		check(g.y > img.get_height() * 0.3 and g.y < img.get_height() * 0.7, "%s grip is at chest height" % key)
	return true


func test_hero_sprites_sit_on_the_grid() -> bool:
	for art in _hero_arts():
		var img := _img(art)
		if img == null:
			continue
		eq(_semi(img), 0, art + " has no half-see-through pixels")
		var used := img.get_used_rect()
		check(used.size.y >= HERO_MIN_H and used.size.y <= HERO_MAX_H, "%s body is %d tall (%d..%d)" % [art, used.size.y, HERO_MIN_H, HERO_MAX_H])
		check(used.position.x <= 2 and used.position.y <= 2, art + " canvas hugs the body")
	return true


func test_every_weapon_can_be_held() -> bool:
	check(Rig.weapons().has(Rig.DEFAULT_WEAPON), "the shield is a weapon")
	for id in Rig.weapons():
		var w: Dictionary = Rig.weapons()[id]
		var tex := Rig.weapon_texture(id)
		check(tex != null, id + " art loads")
		if tex == null:
			continue
		var gp: Array = w.get("grip", [])
		check(gp.size() == 2 and gp[0] >= 0 and gp[1] >= 0 and gp[0] < tex.get_width() and gp[1] < tex.get_height(), id + " grip is on the weapon")
		check(str(w.get("layer", "front")) in ["front", "back"], id + " layer is front or back")
		eq(_semi(_img(str(w["art"]))), 0, id + " has no half-see-through pixels")
	return true


func test_weapon_lands_in_the_hand() -> bool:
	# drawn 1:1 at the origin: the weapon's grip pixel is the hero's grip pixel
	for art in _hero_arts():
		var id: String = _hero_arts()[art]
		var size := Vector2((load(art) as Texture2D).get_size())
		var at := Rig.weapon_pos(Rect2(Vector2.ZERO, size), size, 0.0, id)
		var w := Rig.weapon()
		eq(at + Vector2(w["grip"][0], w["grip"][1]), Rig.grip(id, size), id + " weapon grip meets the hand")
	return true


func test_monster_sprites_have_no_soft_pixels() -> bool:
	for id in WorldTheme.MONSTER_ART:
		var img := _img(WorldTheme.MONSTER_ART[id])
		check(img != null, id + " art loads")
		if img != null:
			eq(_semi(img), 0, id + " has no half-see-through pixels")
	return true


## Full-body hero clips (game/ui/hero_swing.gd): every listed clip belongs to
## a shop hero and a weapon, has all its frames, hard-edged on the grid, and
## its ready frame stands about as tall as the hero sprite.
## The bow is drawn before it is let go, and that takes longer than a swing.
func test_the_bow_is_drawn_then_let_go() -> bool:
	const HeroSwing := preload("res://game/ui/hero_swing.gd")
	var f := FileAccess.open(HeroSwing.PATH, FileAccess.READ)
	var swings: Dictionary = JSON.parse_string(f.get_as_text()).get("swings", {})
	for hero in swings:
		var c := HeroSwing.clip(hero, "bow", "attack")
		var order: Array = c.get("order", [])
		var release := int(c.get("release", -1))
		check(release > 0 and release < order.size(), "%s lets go partway through the shot" % hero)
		for n in order + c.get("load", []):
			check(int(n) >= 0 and int(n) < int(c["frames"]), "%s bow step %d is a frame" % [hero, int(n)])
		check(HeroSwing.length(hero, "bow", "attack") > HeroSwing.length(hero, "sword", "attack") * 1.5, "%s bow shot is longer than a sword swing" % hero)
		check(HeroSwing.release(hero, "bow") >= 0.6, "%s holds the bow before the arrow goes" % hero)
	return true


func test_hero_clips_are_whole() -> bool:
	const HeroSwing := preload("res://game/ui/hero_swing.gd")
	var keys := {}
	for art in _hero_arts():
		keys[str(art).get_file().get_basename()] = art
	var weapons := ["basic_shield", "acorn_shield", "sword", "bow", "warhammer", "frost_wand", "magic_staff", "boomerang"]
	var f := FileAccess.open(HeroSwing.PATH, FileAccess.READ)
	check(f != null, "content/hero_swings.json opens")
	var swings: Dictionary = JSON.parse_string(f.get_as_text()).get("swings", {})
	for hero in swings:
		check(keys.has(hero), "%s is a shop hero's art" % hero)
		for weapon in swings[hero]:
			check(weapon in weapons, "%s/%s is a weapon" % [hero, weapon])
			for kind in HeroSwing.KINDS:
				var c := HeroSwing.clip(hero, weapon, kind)
				check(int(c.get("frames", 0)) >= 4 and float(c.get("fps", 0)) > 0.0, "%s/%s has a %s clip" % [hero, weapon, kind])
				for i in int(c.get("frames", 0)):
					var img := _img(HeroSwing.path(hero, weapon, kind, i))
					check(img != null, "%s/%s %s frame %d loads" % [hero, weapon, kind, i])
					if img != null:
						eq(_semi(img), 0, "%s/%s %s_%02d has no half-see-through pixels" % [hero, weapon, kind, i])
			if keys.has(hero):
				var ready := _img(HeroSwing.path(hero, weapon, "attack", 0))
				var body := _img(keys[hero])
				if ready != null and body != null:
					var h := float(ready.get_used_rect().size.y)
					var b := float(body.get_used_rect().size.y)
					check(h > b * 0.8 and h < b * 1.7, "%s/%s ready pose is %d tall vs hero %d" % [hero, weapon, h, b])
	return true
