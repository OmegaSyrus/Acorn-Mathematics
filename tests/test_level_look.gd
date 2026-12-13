extends "res://tests/support/test_case.gd"
## The Level 1 skill ramp (Terrence 2026-12-13): how each world's Level 1
## shows its dice and shields, and what its boss asks (logic/fight/level_look.gd).

const Content := preload("res://logic/core/content.gd")
const LevelLook := preload("res://logic/fight/level_look.gd")
const Fight := preload("res://logic/fight/fight.gd")
const Duel := preload("res://logic/fight/duel.gd")
const Attack := preload("res://logic/fight/attack.gd")
const SeededRng := preload("res://logic/core/rng.gd")


func _lv(id: int) -> Dictionary:
	return Content.levels()[id]


func _fight(lv: Dictionary, monster: String) -> Fight:
	var fg: Dictionary = lv["fight"]
	var f := Fight.new(SeededRng.new(3), int(fg["grade"]), monster, 3)
	f.set_top(int(fg["top"]))
	LevelLook.apply(f, lv)
	return f


func _boss(lv: Dictionary, boss: String) -> Duel:
	var fg := LevelLook.boss_fight(lv, lv["fight"])
	var d := Duel.new(SeededRng.new(4), int(fg["grade"]), boss, Duel.BOSS_HEARTS)
	d.set_top(int(fg["top"]))
	LevelLook.apply(d, lv, true)
	return d


func test_lava_1_counts_then_the_dragon_adds() -> bool:
	var lv := _lv(1)
	check(LevelLook.dice_numbers(lv), "Lava 1 shows the number under its die")
	var f := _fight(lv, "blorp")
	eq(f.attack.dice.size(), 1, "Lava 1 fights: one die")
	eq(f.choice_style, Fight.ChoiceStyle.NUMERALS, "Lava 1 shields: numbers")
	var d := _boss(lv, "skeleton_dragon")
	for i in 40:
		eq(d.attack.dice.size(), 2, "the dragon swings two dice")
		check(d.attack.answer <= 5, "very easy adding: sums to 5")
		d.set_top(5)
	eq(d.choice_style, Fight.ChoiceStyle.NUMERALS, "the dragon's shields: numbers")
	check(d.dice_numbers, "the dragon's dice get their numbers after")
	return true


func test_crystal_1_shows_dice_like_lava_and_the_boss_dots_only() -> bool:
	var lv := _lv(21)
	check(LevelLook.dice_numbers(lv), "Crystal 1 crossing: numbers under the dice")
	var f := _fight(lv, "knocker")
	eq(f.attack.dice.size(), 2, "Crystal 1 fights add two dice")
	eq(f.choice_style, Fight.ChoiceStyle.NUMERALS, "Crystal 1 shields: numbers, as in Lava")
	check(f.dice_numbers, "Crystal 1 fight dice get numbers after")
	var ramp: Array = lv["ramp"]
	eq(int(ramp[0]["move"]["max_answer"]), 5, "the warm-up is the dragon's easy adding")
	eq(ramp[0]["move"]["patterns"], ["++"], "the warm-up adds two dice")
	var d := _boss(lv, "knocker_king")
	eq(d.choice_style, Fight.ChoiceStyle.DICE, "the Crystal boss's shields: dots")
	check(not d.dice_numbers, "the Crystal boss shows no numbers under its dice")
	for i in 2:
		eq(d.die_face(i), Duel.PIPS, "the Crystal boss's dice stay dots")
	check(d.attack.answer <= 6, "small sums")
	return true


func test_bog_1_dots_only_and_the_boss_shows_numbers() -> bool:
	var lv := _lv(31)
	check(not LevelLook.dice_numbers(lv), "Bog 1 crossing: no numbers under the dice")
	var f := _fight(lv, "nixie")
	eq(f.choice_style, Fight.ChoiceStyle.DICE, "Bog 1 shields: dots")
	check(not f.dice_numbers, "Bog 1 fight dice stay dots")
	var mini := Duel.new(SeededRng.new(5), 2, "bog_miniboss", 4)
	LevelLook.apply(mini, lv)
	eq(mini.choice_style, Fight.ChoiceStyle.DICE, "the Wisp pair's shields: dots")
	eq(mini.rule, "pair", "the pair keeps its rule")
	var d := _boss(lv, "jenny_greenteeth")
	eq(d.rule, "numerals", "the Bog boss: a first taste of the numbers alone")
	eq(d.choice_style, Fight.ChoiceStyle.NUMERALS, "the Bog boss's shields: numbers")
	eq(d.die_face(0), Duel.NUMERAL, "the first die is written as its number")
	eq(d.die_face(1), Duel.NUMERAL, "the second die too")
	return true


func test_mushroom_1_adds_from_the_numbers_alone() -> bool:
	var lv := _lv(41)
	check(LevelLook.dice_as_numbers(lv), "Mushroom 1 crossing: dice written as numbers")
	eq(int(lv["move"]["max_answer"]), 10, "sums to 10")
	var f := _fight(lv, "pixie")
	check(f.dice_as_numbers, "Mushroom 1 fights: dice as numbers")
	eq(f.choice_style, Fight.ChoiceStyle.NUMERALS, "number shields")
	for i in 2:
		eq(f.die_face(i), "numeral", "fight die %d written as its number" % i)
	var mini := Duel.new(SeededRng.new(6), 2, "mushroom_miniboss", 4)
	LevelLook.apply(mini, lv)
	eq(mini.rule, "numerals", "Hedley Kow writes every die as a number at Level 1")
	eq(mini.die_face(0), Duel.NUMERAL, "no counting on: die 1 a number")
	eq(mini.die_face(1), Duel.NUMERAL, "die 2 a number")
	var d := _boss(lv, "green_man")
	eq(d.rule, "numerals", "the Green Man: numbers alone")
	eq(d.die_face(1), Duel.NUMERAL, "the Green Man's second die is a number")
	return true


func test_later_levels_keep_the_old_look() -> bool:
	for id in [51, 12, 22, 32, 42]:
		var lv := _lv(id)
		check(not lv.has("boss"), "%s has no boss override" % lv["name"])
		check(not LevelLook.dice_as_numbers(lv), "%s keeps the dots" % lv["name"])
		check(LevelLook.dice_numbers(lv), "%s keeps numbers under the dice" % lv["name"])
	return true
