extends RefCounted
## How a level shows its dice and shields, and what its boss asks
## (Terrence 2026-12-13, the Level 1 skill ramp). Pure data, no nodes.
##
## A level in content/levels.json may carry:
##   "dice_numbers": false  the dice show their dots only: no number under a
##                          die in the crossing, nor after a fight's answer
##                          (the Bog: "just the dice with pips, no numbers").
##   "shields": "numbers" or "dots"  how the four choices of a fight and of
##                          the miniboss duel are drawn. Left out: a one-die
##                          fight shows numbers, a two-dice fight dots, a
##                          duel numbers (as before).
##   "boss": {...}          the boss duel at the end of the crossing, which
##                          brings in the next world's idea early:
##       "fight"   {grade, top}  its math, else the level's own;
##       "rule"    a Duel rule (total, lantern, count_on, numerals), else
##                 the boss's own;
##       "shields", "dice_numbers"  as above, else the level's.
## Level 1 (2026-12-13): the Lava dragon brings very easy adding, the
## Crystal boss small sums in dots only, the Bog boss counting on (the
## Mushroom Forest's idea).

const Fight = preload("res://logic/fight/fight.gd")

const NUMBERS := "numbers"
const DOTS := "dots"


## The boss entry of a level, {} none.
static func boss_of(lv: Dictionary) -> Dictionary:
	return lv.get("boss", {})


## The fight a boss duel asks: the boss's own math, else `own`.
static func boss_fight(lv: Dictionary, own: Dictionary) -> Dictionary:
	return boss_of(lv).get("fight", own)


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
	fight.dice_numbers = bool(src.get("dice_numbers", true))
	match str(src.get("shields", "")):
		NUMBERS:
			fight.choice_style = Fight.ChoiceStyle.NUMERALS
		DOTS:
			fight.choice_style = Fight.ChoiceStyle.DICE
