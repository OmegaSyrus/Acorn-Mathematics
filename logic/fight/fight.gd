extends RefCounted
## One fight: a run of exchanges until the hero or the monster is out of
## hearts. Pure logic, no timers: the game calls choose() on a tap and
## next_exchange() when the block or bash has finished playing.
##
##   WIND_UP --choose()--> RESOLVING --next_exchange()--> WIND_UP ...
##                     \--> WON  (monster collapses)
##                     \--> LOST (hero collapses)
##
## With a shield two phases take turns, the monster first:
##   BLOCK: the monster attacks; the child picks the right shield to block it.
##          A wrong shield lets the blow land: the hero loses a heart.
##   BASH:  the hero's "Shield bash"; a right shield costs the monster a
##          heart, a wrong one just misses (no heart lost).
## Other weapons can charge, deal multiple damage or earn a bonus roll.
## All wait as long as the child needs.

const AttackGen = preload("res://logic/fight/attack_gen.gd")
const GradesLib = preload("res://logic/core/grades.gd")

enum State { WIND_UP, RESOLVING, WON, LOST }

enum Phase { BLOCK, BASH, STRIKE, DRAW, SHOOT, BONUS }

## What the choices look like on screen. Monster fights use dice faces,
## except at Acorn: there the rolled die shows dots and the shields show big
## numerals, so the child picks the number that matches the dots instead of
## matching dots to the same dots (Terrence, 2026-10-28). The miniboss duel
## uses numerals at every grade.
enum ChoiceStyle { DICE, NUMERALS }

## What losing costs. The path layer acts on this; the fight only reports it.
enum OnLoss { RESTART_AREA, RESTART_DUEL }

const HERO_HEARTS := 3

var rng
var grade: int
var monster_id: String
var choice_style: int = ChoiceStyle.DICE
## Whether each die's number shows under it after the answer (logic/fight/
## level_look.gd: the Bog and the Crystal boss show dots only).
var dice_numbers := true
## Whether the dice are written as their numbers instead of dots (a tap
## peeks at the dots; the Mushroom Forest at Level 1, level_look.gd).
var dice_as_numbers := false
var on_loss: int = OnLoss.RESTART_AREA

var hero_hearts: int = HERO_HEARTS
var monster_hearts: int
var monster_max_hearts: int
var state: int = State.WIND_UP
var phase: int = Phase.BLOCK
var weapon: String
var charge := 0
var took_damage := false
var _next_phase: int
## Hearts the hero can have at most: 3, or more when a heart picked up on the
## crossing carries into the fight.
var hero_max_hearts: int = HERO_HEARTS
var attack
## A level's fight top (docs/difficulty-plan.md 1.5), 0 = the grade's own.
var top := 0
## How many dice a Sprout swing adds and their highest face, 0 = the
## grade's own (two dice, 1 to 6). The Level 1 ramp sheet's fights.
var dice_count := 0
var die_max := 0
## The red die's highest face: > 0 makes every swing green dice minus one
## red die (the Level 2 ramp sheet, AttackGen.generate).
var red_max := 0
var fact := {}
var matching := false
var first_number := false
var number_dots := false
## Ellwynn counts every pip, from one, as the child taps them and after a
## wrong answer (the Lava dragon at Level 1, logic/fight/level_look.gd).
var count_all := false
var exchange_count: int = 0
var right_count: int = 0
var wrong_count: int = 0


## first_strike: the monster starts one heart down (a mimic whose lock the
## child answered right).
func _init(p_rng, p_grade: int, p_monster_id: String, p_monster_hearts: int, first_strike := false,
		p_weapon := "basic_shield") -> void:
	rng = p_rng
	weapon = p_weapon
	_reset_weapon()
	grade = p_grade
	monster_id = p_monster_id
	monster_max_hearts = p_monster_hearts
	monster_hearts = p_monster_hearts - (1 if first_strike else 0)
	if grade == GradesLib.Grade.ACORN:
		choice_style = ChoiceStyle.NUMERALS
	assert(monster_hearts >= 1, "Fight: monster must start with a heart")
	_wind_up()


func _reset_weapon() -> void:
	if weapon != "magic_staff":
		charge = 0
	took_damage = false
	match weapon:
		"basic_shield", "acorn_shield":
			phase = Phase.BLOCK
		"bow":
			phase = Phase.DRAW
		_:
			phase = Phase.STRIKE


## Count the attack's damage and set up the next roll. Keep the current
## phase until the screen has played its reaction.
func _damage(right: bool) -> int:
	_next_phase = phase
	match phase:
		Phase.BLOCK:
			charge = 1 if right and weapon == "acorn_shield" else 0
			_next_phase = Phase.BASH
			return 0
		Phase.BASH:
			_next_phase = Phase.BASH if charge == 1 else Phase.BLOCK
			charge = 0
		Phase.DRAW:
			_next_phase = Phase.SHOOT if right else Phase.DRAW
			return 0
		Phase.SHOOT:
			_next_phase = Phase.DRAW
			return 3 if right else 0
		Phase.BONUS:
			_next_phase = Phase.STRIKE
		Phase.STRIKE:
			match weapon:
				"boomerang":
					if right:
						_next_phase = Phase.BONUS
				"warhammer":
					# One hit followed by a double hit. A miss breaks the chain.
					charge = 1 if right and charge == 0 else 0
					return (1 if charge else 2) if right else 0
				"frost_wand":
					# Once frozen, hold the protection until the next mistake.
					charge = mini(2, charge + 1) if right else 0
				"magic_staff":
					if right:
						charge = (charge + 1) % 3
						if charge == 0:
							hero_hearts = mini(hero_max_hearts, hero_hearts + 1)
	return 1 if right else 0


## The child taps choice `index` (0..3). Returns the outcome so the game can
## play the right reaction:
##   phase:          the roll just answered
##   right:          whether the answer was correct
##   hero_hit, monster_hit: who lost a heart, if anyone
##   answer_index:   which choice was right, to light it after the answer
##   answer:         the number, to fade in beside the dots
##   hero_hearts, monster_hearts: after this exchange
##   state:          RESOLVING, WON or LOST
func choose(index: int) -> Dictionary:
	assert(state == State.WIND_UP, "Fight.choose: not waiting for a choice")
	assert(index >= 0 and index < attack.choices.size())
	exchange_count += 1
	var right: bool = attack.is_right(index)
	var old_hearts := hero_hearts
	var frozen := weapon == "frost_wand" and charge == 2
	var hero_hit := not right and not frozen and phase != Phase.BASH and phase != Phase.BONUS
	var damage := mini(monster_hearts, _damage(right))
	if right:
		right_count += 1
	else:
		wrong_count += 1
	monster_hearts -= damage
	if hero_hit:
		hero_hearts -= 1
		took_damage = true
	if monster_hearts <= 0:
		state = State.WON
	elif hero_hearts <= 0:
		state = State.LOST
	else:
		state = State.RESOLVING
	return {
		"phase": phase,
		"right": right,
		"monster_hit": damage > 0,
		"damage": damage,
		"hero_hit": hero_hit,
		"healed": hero_hearts > old_hearts,
		"absorbed": frozen and not right,
		"chosen_index": index,
		"answer_index": attack.answer_index,
		"answer": attack.answer,
		"hero_hearts": hero_hearts,
		"monster_hearts": monster_hearts,
		"state": state,
	}


func next_exchange() -> void:
	assert(state == State.RESOLVING, "Fight.next_exchange: fight is not mid-exchange")
	phase = _next_phase
	_wind_up()


## The hero starts with `n` hearts (a heart from the crossing can make it 4
## or more); the hearts row grows to fit.
func set_hero_hearts(n: int) -> void:
	hero_hearts = maxi(1, n)
	hero_max_hearts = maxi(HERO_HEARTS, hero_hearts)


func is_over() -> bool:
	return state == State.WON or state == State.LOST


## Caps the answers at a level's fight top and draws the first swing again.
func set_top(t: int) -> void:
	top = t
	if state == State.WIND_UP:
		_wind_up()


## A level's fight entry {grade, top, dice, die_max, red_max}: caps and dice for
## the swings, then draws the first swing again.
func set_math(fg: Dictionary) -> void:
	matching = fg.get("matching", false)
	fact = fg.get("fact", {})
	if not fact.is_empty():
		choice_style = ChoiceStyle.NUMERALS
	dice_count = int(fg.get("dice", 0))
	die_max = int(fg.get("die_max", 0))
	red_max = int(fg.get("red_max", 0))
	set_top(int(fg.get("top", 0)))


func _wind_up() -> void:
	attack = AttackGen.generate(rng, grade, top, dice_count, die_max, red_max, fact, exchange_count, matching)
	state = State.WIND_UP


## How die i of the current swing is shown: "pips" or "numeral". The duel's
## rules add to this (logic/fight/duel.gd).
func die_face(_i: int) -> String:
	return "numeral" if dice_as_numbers or (first_number and _i == 0) else "pips"
