extends "res://tests/support/test_case.gd"
## Level 1 per Terrence's Difficulty Ramp sheet (2026-12-13, second pass):
## every world counts pips; the crossing, the miniboss and the boss each
## have their own dice (logic/fight/level_look.gd, content/levels.json).

const FirstTurn := preload("res://logic/core/first_turn.gd")
const Content := preload("res://logic/core/content.gd")
const LevelLook := preload("res://logic/fight/level_look.gd")
const Fight := preload("res://logic/fight/fight.gd")
const Duel := preload("res://logic/fight/duel.gd")
const Attack := preload("res://logic/fight/attack.gd")
const SeededRng := preload("res://logic/core/rng.gd")
const LevelGen := preload("res://logic/core/level_gen.gd")


func _lv(id: int) -> Dictionary:
	return Content.levels()[id]


func _fight(lv: Dictionary, monster: String) -> Fight:
	var fg: Dictionary = lv["fight"]
	var f := Fight.new(SeededRng.new(3), int(fg["grade"]), monster, 3)
	f.set_math(fg)
	LevelLook.apply(f, lv)
	return f


func _mini(lv: Dictionary, mini: String) -> Duel:
	var fg := LevelLook.miniboss_fight(lv, lv["fight"])
	var d := Duel.new(SeededRng.new(5), int(fg["grade"]), mini, Duel.MINIBOSS_HEARTS)
	d.set_math(fg)
	LevelLook.apply(d, lv)
	return d


## Many swings of fight f: [dice counts seen, highest face, highest answer,
## lowest answer]; every die drawn as dots.
func _swings(f, n := 120) -> Dictionary:
	var out := {"sizes": {}, "face": 0, "hi": 0, "lo": 999, "pips": true}
	for k in n:
		var a = f.attack
		out["sizes"][a.dice.size()] = true
		for i in a.dice.size():
			out["face"] = maxi(out["face"], a.dice[i])
			out["pips"] = out["pips"] and f.die_face(i) == "pips"
		out["hi"] = maxi(out["hi"], a.answer)
		out["lo"] = mini(out["lo"], a.answer)
		eq(a.choices.size(), 4, "four shields")
		check(a.choices.has(a.answer), "the answer is a shield")
		f._wind_up()
	return out


## Every roll of the crossing's own stage (after the warm-up).
func _crossing(lv: Dictionary) -> Dictionary:
	var move: Dictionary = lv["move"]
	var rng := SeededRng.new(9)
	var out := {"sizes": {}, "face": 0, "hi": 0, "lo": 999}
	for k in 200:
		var a: int = LevelGen.draw_answer(move, rng)
		var p := LevelGen.generate_for(lv, rng, a, a)
		var sum := 0
		for d in p["dice"]:
			out["face"] = maxi(out["face"], int(d))
			sum += int(d)
		eq(sum, a, "the dice add to the stone")
		out["sizes"][p["dice"].size()] = true
		out["hi"] = maxi(out["hi"], a)
		out["lo"] = mini(out["lo"], a)
	return out


func _boss(lv: Dictionary, boss: String) -> Duel:
	var fg := LevelLook.boss_fight(lv, lv["fight"])
	var d := Duel.new(SeededRng.new(4), int(fg["grade"]), boss, Duel.BOSS_HEARTS)
	d.set_math(fg)
	LevelLook.apply(d, lv, true)
	return d


func test_intro_follows_the_swing() -> bool:
	for i in 3:
		for applies in [true, false]:
			eq(FirstTurn.miniboss_cues(FirstTurn.WORLD_ORDER[i], applies), ["D%d" % (i + 1)], "one intro")
	for i in range(1, 11):
		var mushroom := _mini(_lv(40 + i), "mushroom_miniboss")
		var space := _mini(_lv(50 + i), "space_miniboss")
		eq(FirstTurn.miniboss_cues("mushroom_forest", mushroom.supports_intro("count_on")),
				["D9", "D4"] if i in [3,4,6] else ["D9"], "Hedley Kow before lesson")
		eq(FirstTurn.miniboss_cues("space", space.supports_intro("numerals")),
				["D10", "D5"] if i in [3,4,6,7,8,9,10] else ["D10"], "Ratatoskr before lesson")
		eq(mushroom.supports_intro("count_on"), i in [3,4,6], "D4 at Level %d" % i)
		eq(space.supports_intro("numerals"), i in [3,4,6,7,8,9,10], "D5 at Level %d" % i)
	for id in [41, 42, 45, 47, 48, 49, 50]:
		var m := _mini(_lv(id), "mushroom_miniboss")
		check(not m.supports_intro("count_on"), "no addition cue for dots, red dice or groups at %d" % id)
		check(m.opener() != "Count on!", "no written addition cue at %d" % id)
	var d := _mini(_lv(41), "mushroom_miniboss")
	d.rule = "count_on"
	check(d.supports_intro("count_on"), "count on from one numeral with dots")
	d.dice_as_numbers = true
	check(not d.supports_intro("count_on"), "no dots to count on")
	check(not _mini(_lv(51), "space_miniboss").supports_intro("numerals"), "dots only")
	return true


func test_lava_1_counts_pips_to_4_then_6_then_two_dice() -> bool:
	var lv := _lv(1)
	var c := _crossing(lv)
	eq(c["sizes"].keys(), [1], "Lava crossing: one die")
	eq(c["hi"], 4, "counting pips to 4")
	var f := _fight(lv, "blorp")
	var s := _swings(f)
	eq(s["sizes"].keys(), [1], "Lava fights: one die")
	check(s["hi"] <= 4, "Lava fights to 4")
	eq(f.choice_style, Fight.ChoiceStyle.NUMERALS, "Lava 1 shields: numbers")
	var m := _mini(lv, "lava_miniboss")
	s = _swings(m)
	eq(s["sizes"].keys(), [1], "the miniboss: one die")
	eq(s["hi"], 6, "the miniboss: pips to 6")
	var d := _boss(lv, "skeleton_dragon")
	s = _swings(d)
	eq(s["sizes"].keys(), [2], "the dragon swings two dice")
	eq(s["face"], 4, "up to 4 on each")
	check(s["pips"], "dots")
	check(d.count_all, "Ellwynn counts all the pips at the dragon")
	check(not _mini(lv, "lava_miniboss").count_all, "not at the miniboss")
	return true


func test_crystal_1() -> bool:
	var lv := _lv(21)
	var c := _crossing(lv)
	eq(c["sizes"].keys(), [2], "Crystal crossing: two dice")
	eq(c["hi"], 8, "up to 8")
	var s := _swings(_mini(lv, "crystal_miniboss"))
	eq(s["sizes"].keys(), [2], "minibosses: two dice")
	check(s["hi"] > 8 and s["hi"] <= 12, "minibosses: up to 12")
	check(s["pips"], "the lantern keeps the dots")
	var d := _boss(lv, "knocker_king")
	s = _swings(d)
	eq(s["sizes"].keys(), [3], "the Crystal boss: three dice")
	eq(s["face"], 3, "up to 3 on each")
	check(not d.dice_numbers, "no numbers under the boss's dice")
	eq(d.choice_style, Fight.ChoiceStyle.NUMERALS, "the Crystal boss's shields show numbers (Terrence 2026-12-14)")
	return true


func test_bog_1() -> bool:
	var lv := _lv(31)
	check(not LevelLook.dice_numbers(lv), "Bog 1 crossing: no numbers under the dice")
	var c := _crossing(lv)
	eq(c["sizes"].keys(), [3], "Bog crossing: three dice")
	eq(c["face"], 4, "up to 4 on each")
	var m := _mini(lv, "bog_miniboss")
	eq(m.rule, "pair", "the Wisp pair keeps its rule")
	var s := _swings(m)
	eq(s["sizes"].keys(), [3], "minibosses: three dice")
	check(s["hi"] <= 12 and s["face"] > 4, "minibosses: to 12, any face")
	var d := _boss(lv, "jenny_greenteeth")
	eq(d.rule, "total", "Jenny Greenteeth: plain dots, no numerals")
	s = _swings(d)
	eq(s["sizes"].keys(), [3], "the Bog boss: three dice")
	eq(s["face"], 5, "up to 5 on each")
	check(s["pips"], "dots")
	eq(d.choice_style, Fight.ChoiceStyle.NUMERALS, "number shields past 12")
	return true


func test_mushroom_1_counts_pips() -> bool:
	var lv := _lv(41)
	check(not LevelLook.dice_as_numbers(lv), "Mushroom 1: dots again, not numbers alone")
	var c := _crossing(lv)
	eq(c["sizes"].keys(), [3], "Mushroom crossing: three dice")
	eq(c["hi"], 16, "up to 16")
	var f := _fight(lv, "pixie")
	check(_swings(f)["pips"], "fights in dots")
	var m := _mini(lv, "mushroom_miniboss")
	eq(m.rule, "total", "the Hedley Kow shows dots at Level 1")
	var s := _swings(m)
	eq(s["sizes"].keys(), [3], "minibosses: three dice")
	check(s["hi"] > 16 and s["hi"] <= 18, "minibosses: to 18")
	check(s["pips"], "dots")
	var d := _boss(lv, "green_man")
	eq(d.rule, "total", "the Green Man shows dots")
	s = _swings(d)
	eq(s["sizes"].keys(), [4], "the boss: four dice")
	eq(s["face"], 3, "up to 3 on each")
	return true


func test_space_1_counts_pips() -> bool:
	var lv := _lv(51)
	var c := _crossing(lv)
	eq(c["sizes"].keys(), [4], "Space crossing: four dice")
	eq(c["face"], 4, "up to 4 on each")
	eq(c["hi"], 16, "to 16")
	var m := _mini(lv, "space_miniboss")
	eq(m.rule, "total", "Ratatoskr shows dots at Level 1")
	var s := _swings(m)
	eq(s["sizes"].keys(), [4], "minibosses: four dice")
	eq(s["face"], 5, "up to 5 on each")
	check(s["pips"], "dots")
	var d := _boss(lv, "fenrir")
	eq(d.rule, "total", "Fenrir shows dots")
	s = _swings(d, 300)
	eq(s["sizes"].keys(), [4], "the boss: four dice")
	check(s["hi"] > 18 and s["hi"] <= 24, "to 24")
	check(s["pips"], "dots")
	return true


func test_later_levels_keep_the_old_look() -> bool:
	# Level 2 follows the ramp sheet too (2026-12-14, test_level2_ramp.gd)
	for id in [13, 23, 33, 43, 53]:
		var lv := _lv(id)
		check(not lv.has("boss"), "%s has no boss override" % lv["name"])
		check(not lv.has("miniboss"), "%s has no miniboss override" % lv["name"])
		check(not LevelLook.dice_as_numbers(lv), "%s keeps the dots" % lv["name"])
		check(LevelLook.dice_numbers(lv), "%s keeps numbers under the dice" % lv["name"])
	return true
