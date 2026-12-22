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
		var e := FighterAnim.entry(id)
		check(not e.is_empty(), "%s has no entry" % id)
		check(not FightFx.weapon(id).is_empty(), "%s weapon %s unknown" % [id, e.get("weapon", "")])
		for kind in ["attack", "hurt", "low"]:
			var c := FighterAnim.clip(id, kind)
			check(not c.is_empty(), "%s has no %s clip" % [id, kind])
			if c.is_empty():
				continue
			var tex := FighterAnim.texture(str(c["strip"]))
			var n := int(c["frames"])
			check(tex.get_width() == int(c["size"][0]) * n and tex.get_height() == int(c["size"][1]),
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
