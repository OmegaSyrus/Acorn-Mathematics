extends RefCounted
## How a level shows its dice and shields, and what its boss asks
## (Terrence 2026-12-13, the Level 1 skill ramp). Pure data, no nodes.
##
## A level in content/levels.json may carry:
##   "dice_numbers": false  the dice show their dots only: no number under a
##                          die in the crossing, nor after a fight's answer
##                          (the Bog: "just the dice with pips, no numbers").
##   "dice": "numbers"      every die is written as its number, no dots (a
##                          tap peeks at the dots): the Mushroom Forest at
##                          Level 1, adding from the numbers alone.
##   "rule": a Duel rule    the miniboss duel's rule at this level.
##   "shields": "numbers" or "dots"  how the four choices of a fight and of
##                          the miniboss duel are drawn. Left out: a one-die
##                          fight shows numbers, a two-dice fight dots, a
##                          duel numbers (as before).
##   "miniboss": {"fight": {...}}  the miniboss duel's math, else the
##                          level's own.
##   "boss": {...}          the boss duel at the end of the crossing:
##       "fight"   {grade, top, dice, die_max}  its math, else the level's;
##       "count_all" true   Ellwynn counts every pip from one as the child
##                 taps them and after a wrong answer (the Lava dragon);
##       "rule"    a Duel rule (total, lantern, count_on, numerals), else
##                 the boss's own;
##       "shields", "dice_numbers"  as above, else the level's.
## A fight entry may also set "dice" (how many dice a Sprout swing adds, 3
## or 4) and "die_max" (their highest face): see AttackGen.generate.
## Level 1 follows Terrence's Difficulty Ramp sheet (2026-12-13, second
## pass): every world counts pips, the crossing, the minibosses and the
## boss each with their own dice (content/levels.json); the numbers-alone
## look ("dice": "numbers") is no longer used at Level 1.
## Level 2 follows the same sheet (2026-12-14): a fight or move with
## "red_max" is green dice minus one red die; its dice show green and red
## pips and a black result die after the "=" (game/ui/result_dice.gd).

const Fight = preload("res://logic/fight/fight.gd")

const NUMBERS := "numbers"
const DOTS := "dots"


## The boss entry of a level, {} none.
static func boss_of(lv: Dictionary) -> Dictionary:
	return lv.get("boss", {})


## The fight a boss duel asks: the boss's own math, else `own`.
static func boss_fight(lv: Dictionary, own: Dictionary) -> Dictionary:
	return boss_of(lv).get("fight", own)


## The fight a miniboss duel asks: the level's "miniboss" entry, else `own`.
static func miniboss_fight(lv: Dictionary, own: Dictionary) -> Dictionary:
	return lv.get("miniboss", {}).get("fight", own)


## Whether the crossing's dice are written as numbers (no dots).
static func dice_as_numbers(lv: Dictionary) -> bool:
	return str(lv.get("dice", "")) == NUMBERS


## Whether the crossing's dice show their number under them.
static func dice_numbers(lv: Dictionary) -> bool:
	return bool(lv.get("dice_numbers", true))


## Dresses a fight or duel for level lv: shields, numbers under the dice
## and, for the boss, its rule.
static func apply(fight, lv: Dictionary, boss := false) -> void:
	var src := lv
	if boss:
		src = lv.duplicate()
		src.merge(boss_of(lv), true)
	if src.has("rule") and "rule" in fight:
		fight.rule = str(src["rule"])
	fight.dice_as_numbers = dice_as_numbers(src)
	fight.first_number = str(src.get("dice", "")) == "first"
	fight.number_dots = str(src.get("dice", "")) == "number_dots"
	fight.count_all = boss and bool(src.get("count_all", false))
	fight.dice_numbers = bool(src.get("dice_numbers", true))
	match str(src.get("shields", "")):
		NUMBERS:
			fight.choice_style = Fight.ChoiceStyle.NUMERALS
		DOTS:
			fight.choice_style = Fight.ChoiceStyle.DICE
