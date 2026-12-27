## Fighter reaction clips and weapons (content/fighter_anims.json, 2026-12-21).
extends "res://tests/support/test_case.gd"

const FighterAnim := preload("res://game/fight/fighter_anim.gd")
const FightFx := preload("res://game/fight/fight_fx.gd")
const Monsters := preload("res://logic/fight/monsters.gd")

const KINDS := ["melee", "projectile"]
const IMPACTS := ["fire", "smash", "slash", "bite", "shatter", "splash", "puff", "sparkle", "zap"]


## Every fighter on the roster (and each Wisp) has a weapon and an attack
## and hurt clip whose strip exists and matches its frame size.
func test_every_fighter_has_clips() -> bool:
	var ids: Array = Monsters.ROSTER.keys().filter(func(i): return i != "bog_miniboss")
	ids.append_array(["wisp_king", "wisp_queen"])
	for id in ids:
		var fighter := FighterAnim.new(id)
		var e := FighterAnim.entry(id)
		check(not e.is_empty(), "%s has no entry" % id)
		check(not FightFx.weapon(id).is_empty(), "%s weapon %s unknown" % [id, e.get("weapon", "")])
		for kind in ["attack", "hurt", "low"]:
			var c := FighterAnim.clip(id, kind)
			check(not c.is_empty(), "%s has no %s clip" % [id, kind])
			if c.is_empty():
				continue
			var tex := fighter.texture(str(c["strip"]))
			var n := int(c["frames"])
			var size := Vector2i(c["size"][0], c["size"][1])
			var columns := int(tex.get_width() / size.x)
			check(columns > 0 and tex.get_width() == columns * size.x and tex.get_height() == ceili(float(n) / columns) * size.y,
					"%s %s strip size" % [id, kind])
	return true


## Weapons name a known kind and impact; a projectile's frames exist.
func test_weapons() -> bool:
	var ws: Dictionary = FighterAnim.data().get("weapons", {})
	check(ws.size() >= 20, "weapons listed")
	for w in ws:
		var d: Dictionary = ws[w]
		check(KINDS.has(str(d.get("kind", ""))), "%s kind" % w)
		check(IMPACTS.has(str(d.get("impact", ""))), "%s impact" % w)
		if str(d["kind"]) == "projectile":
			check(not d.get("art", []).is_empty(), "%s has art" % w)
			for p in d.get("art", []):
				check(ResourceLoader.exists(str(p)), "%s art %s" % [w, p])
	return true


## Clips play, land on their hit frame and end (or loop).
func test_clip_timing() -> bool:
	var a := FighterAnim.new("blorp", 1.0)
	var secs := a.play("attack", 10.0)
	check(secs > 0.3, "attack has length")
	check(a.frame(10.0) == 0, "starts on frame 0")
	check(a.contact_time("attack") < secs, "contact inside the clip")
	check(a.frame(10.0 + secs + 0.01) == -1, "ends")
	a.play("low", 20.0, true)
	check(a.frame(20.0 + 100.0) >= 0, "a loop keeps going")
	var none := FighterAnim.new("nobody", 1.0)
	check(none.play("attack", 0.0) == 0.0 and none.frame(0.0) == -1, "no clip, nothing drawn")
	return true


func test_texture_cache_lifetime() -> bool:
	const HeroSwing := preload("res://game/ui/hero_swing.gd")
	var fighter := FighterAnim.new("blorp")
	var path := str(FighterAnim.clip("blorp", "attack")["strip"])
	var strip := fighter.texture(path)
	check(strip == fighter.texture(path), "an exchange reuses the strip")
	var other := FighterAnim.new("craggy")
	check(other._tex.is_empty(), "a fresh opponent starts without prior textures")
	HeroSwing.frame("fox", "sword", "attack", 0)
	HeroSwing.frame("fox", "sword", "hit", 0)
	eq(HeroSwing._tex.size(), 2, "the current hero reuses both poses")
	HeroSwing.frame("fox", "bow", "attack", 0)
	eq(HeroSwing._tex.size(), 1, "changing weapon drops the old clips")
	HeroSwing.frame("turtle", "bow", "attack", 0)
	eq(HeroSwing._tex.size(), 1, "changing hero drops the old clips")
	return true


## The streak counts right answers, words at 3 and 5, and resets on a miss.
func test_streak() -> bool:
	FightFx.streak_count = 0
	var fx := FightFx.new(1.0)
	check(fx.answer(true, 0.0) == "", "1")
	check(fx.answer(true, 0.0) == "", "2")
	check(fx.answer(true, 0.0) == "Wow!", "3 says Wow!")
	fx.answer(true, 0.0)
	check(fx.answer(true, 0.0) == "Super!", "5 says Super!")
	check(FightFx.streak_power() == 1.0, "full glow at 5")
	fx.answer(false, 1.0)
	check(FightFx.streak_count == 0 and fx.streak_lost_from == 5, "a miss puffs it out")
	return true


## Every enemy weapon has its PixelLab impact, every thrown one its cast flash
## (2026-12-27), and every strip in content/fight_fx.json loads with whole frames.
func test_fight_fx_strips() -> bool:
	for w in FighterAnim.data().get("weapons", {}):
		check(not FightFx.strip("impact/" + w).is_empty(), "impact strip for " + w)
		if str(FighterAnim.data().weapons[w].get("kind", "")) == "projectile":
			check(not FightFx.strip("cast/" + w).is_empty(), "cast strip for " + w)
	for k in ["hero/block", "heart/pulse", "heart/break", "heart/gain", "hero/basic_shield", "hero/acorn_shield", "hero/sword",
			"hero/bow", "hero/warhammer", "hero/frost_wand", "hero/magic_staff", "hero/boomerang"]:
		check(not FightFx.strip(k).is_empty(), k)
	for k in FightFx.strips():
		var st := FightFx.strip(k)
		var t: Texture2D = load(st.path)
		eq(t.get_width() % int(st.frames), 0, k + " whole frames")
		eq(Vector2i(t.get_width() / int(st.frames), t.get_height()), Vector2i(st.size[0], st.size[1]), k + " frame size")
	return true

