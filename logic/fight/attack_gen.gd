extends RefCounted
## Builds monster attacks: the dice the monster swings with, the right answer,
## and four choices (one right, three near misses). Pure logic, no nodes.
##
## Near-miss rules (plan section 05):
## - Wrong choices are numbers a child really mixes up. First pick: one of the
##   attack dice on its own, the answer plus one, the answer minus one, and
##   at Sapling the target itself. Next: the answer plus or minus two, and at
##   Oak the dice added instead of subtracted. Plus or minus three is only a
##   filler, used when nothing nearer fits on that side.
## - Every choice is a whole number from 1 up to the grade's top value, all
##   four are different, and exactly one is right.
## - Where the right answer sits among the four (smallest, second, third,
##   largest) is drawn first, evenly, and the dice are rolled again until
##   the near misses can fill that spot. So "always tap the biggest" or
##   "always tap the smallest" wins exactly as often as guessing.

const Facts = preload("res://logic/core/facts.gd")
const Attack = preload("res://logic/fight/attack.gd")
const GradesLib = preload("res://logic/core/grades.gd")

const CHOICE_COUNT := 4
const MIN_VALUE := 1
## Rolls tried for one attack before giving up. The rarest case (Oak with the
## answer as the largest choice) fits about one roll in eight.
const MAX_ROLLS := 1000


## Largest value a choice can show. Acorn stays on one die.
static func max_value(grade: int) -> int:
	return 6 if grade == GradesLib.Grade.ACORN else 12


## Every value the rules allow as a wrong choice for this attack, in tiers.
## Tiers 0 and 1 are near misses; tier 2 is filler. Used by the generator
## and by the fuzz tests.
static func near_miss_tiers(attack) -> Array:
	var a: int = attack.answer
	var primary: Array[int] = [a - 1, a + 1]
	var secondary: Array[int] = [a - 2, a + 2]
	match attack.kind:
		Attack.Kind.FACT:
			var groups: int = attack.fact.groups
			if attack.fact.op == "mul":
				primary.append_array([a - groups, a + groups, groups + attack.fact.face])
			else:
				secondary.append(groups)
		Attack.Kind.TWO_DICE:
			primary.append_array(attack.dice)
		Attack.Kind.DIE_AND_TARGET:
			primary.append(attack.dice[0])
			primary.append(attack.target)
		Attack.Kind.MOVE_AND_SLIP:
			primary.append_array(attack.dice)
			secondary.append(attack.dice[0] + attack.dice[1])
		Attack.Kind.PLUS_MINUS:
			# the green total (forgot to take away) first, the red die later
			var green := 0
			for i in attack.dice.size() - 1:
				green += attack.dice[i]
			primary.append(green)
			secondary.append(attack.dice[attack.dice.size() - 1])
	return [primary, secondary, [a - 3, a + 3]]


## top > 0 caps the answer (a level's fight top, docs/difficulty-plan.md
## 1.5): rolls over it are rolled again, and choices stay at or under it.
## dice > 2 or die_max 1..5 (Sprout only; the Level 1 ramp sheet, Terrence
## 2026-12-13): that many dice added, each face 1 to die_max ("3 dice, up
## to 4 on each"). 0 keeps the grade's own dice, so every older roll is
## drawn the same.
## red_max > 0 (the Level 2 ramp sheet, Terrence 2026-12-14): green dice
## (dice of them, default one, each 1 to die_max) minus one red die (1 to
## red_max), the answer at least 1 ("positive up to 4, negative 1-3").
static func generate(rng, grade: int, top := 0, dice := 0, die_max := 0, red_max := 0,
		fact := {}, swing := 0, matching := false):
	if matching or not fact.is_empty():
		var attack = Attack.new()
		attack.grade = grade
		attack.top = top
		if matching:
			var face: int = rng.randi_range(1, 6)
			attack.kind = Attack.Kind.TWO_DICE
			attack.dice.resize(dice)
			attack.dice.fill(face)
			attack.answer = dice * face
		else:
			attack.kind = Attack.Kind.FACT
			attack.fact = Facts.draw(fact, rng, 0, swing)
			attack.answer = attack.fact.answer
			attack.dice.assign(attack.fact.dice)
			if attack.fact.op != "mul":
				attack.top = 6
		# Keep even the endpoints of a times table and Fenrir's related
		# questions. Pick a feasible rank instead of rerolling the fact.
		var low := _side(attack, true)
		var high := _side(attack, false)
		var n: int = rng.randi_range(maxi(0, 3 - _count(high)), mini(3, _count(low)))
		return _choices(rng, attack, low, high, n)
	# How many of the three wrong choices sit below the answer.
	var most_below := CHOICE_COUNT - 1
	if red_max > 0:
		# a take-away's answers stop at the green dice's most less one (Lava
		# 2's crossing: 1 to 3), so the answer can't always be the biggest
		var top_answer := maxi(1, dice) * clampi(die_max if die_max > 0 else 6, 1, 6) - 1
		most_below = clampi(top_answer - 1, 0, CHOICE_COUNT - 1)
	var below_count: int = rng.randi_range(0, most_below)
	var above_count: int = CHOICE_COUNT - 1 - below_count
	for roll in MAX_ROLLS:
		var attack = _roll_take_away(rng, grade, dice, die_max, red_max) if red_max > 0 \
				else _roll(rng, grade, dice, die_max)
		if attack == null:
			return null
		if top > 0 and attack.answer > top:
			continue
		attack.top = top
		var below := _side(attack, true)
		var above := _side(attack, false)
		if _count(below) >= below_count and _count(above) >= above_count:
			return _choices(rng, attack, below, above, below_count)
	assert(false, "AttackGen: no roll fits the near-miss rules")
	return null


static func _choices(rng, attack, below: Array, above: Array, n: int):
	var choices: Array[int] = [attack.answer]
	choices.append_array(_take(rng, below, n))
	choices.append_array(_take(rng, above, CHOICE_COUNT - 1 - n))
	rng.shuffle(choices)
	attack.choices.assign(choices)
	attack.answer_index = choices.find(attack.answer)
	return attack


## Green dice minus a red die, rolled again until the answer is at least 1
## (every pair that fits is as likely as any other).
static func _roll_take_away(rng, grade: int, dice: int, die_max: int, red_max: int):
	var n := maxi(1, dice)
	var dm := clampi(die_max if die_max > 0 else 6, 1, 6)
	var rm := clampi(red_max, 1, 6)
	if n * dm <= 1:
		push_error("AttackGen: green dice can't stay above the red one")
		return null
	for t in MAX_ROLLS:
		var faces: Array[int] = []
		var green := 0
		for i in n:
			var f: int = rng.randi_range(1, dm)
			faces.append(f)
			green += f
		var red: int = rng.randi_range(1, rm)
		if green - red < 1:
			continue
		faces.append(red)
		var attack = Attack.new()
		attack.grade = grade
		attack.kind = Attack.Kind.PLUS_MINUS
		attack.dice.assign(faces)
		attack.answer = green - red
		return attack
	return null


## Rolls the monster's dice for the grade and works out the answer.
static func _roll(rng, grade: int, dice := 0, die_max := 0):
	var attack = Attack.new()
	attack.grade = grade
	if grade == GradesLib.Grade.SPROUT and (dice > 2 or (die_max > 0 and die_max < 6)):
		var n := maxi(2, dice)
		var dm := clampi(die_max if die_max > 0 else 6, 1, 6)
		var faces: Array[int] = []
		var sum := 0
		for i in n:
			var f: int = rng.randi_range(1, dm)
			faces.append(f)
			sum += f
		attack.kind = Attack.Kind.TWO_DICE
		attack.dice.assign(faces)
		attack.answer = sum
		return attack
	match grade:
		GradesLib.Grade.ACORN:
			attack.kind = Attack.Kind.ONE_DIE
			attack.dice.assign([rng.randi_range(1, 6)])
			attack.answer = attack.dice[0]
		GradesLib.Grade.SPROUT:
			attack.kind = Attack.Kind.TWO_DICE
			attack.dice.assign([rng.randi_range(1, 6), rng.randi_range(1, 6)])
			attack.answer = attack.dice[0] + attack.dice[1]
		GradesLib.Grade.SAPLING:
			# Die + ? = target. The missing number is a die face too.
			attack.kind = Attack.Kind.DIE_AND_TARGET
			var missing: int = rng.randi_range(1, 6)
			attack.dice.assign([rng.randi_range(1, 6)])
			attack.target = attack.dice[0] + missing
			attack.answer = missing
		GradesLib.Grade.OAK:
			# Move die minus slip die. The move die is always the bigger one,
			# so the difference is 1 to 5 and never zero.
			attack.kind = Attack.Kind.MOVE_AND_SLIP
			var move: int = rng.randi_range(2, 6)
			var slip: int = rng.randi_range(1, move - 1)
			attack.dice.assign([move, slip])
			attack.answer = move - slip
		_:
			push_error("AttackGen: unknown grade %d" % grade)
			return null
	return attack


## The allowed wrong values on one side of the answer, grouped by tier.
## A value that appears in two tiers counts only in the nearer one.
static func _side(attack, below: bool) -> Array:
	var a: int = attack.answer
	# three or four dice reach past 12 (Mushroom and Space, Level 1)
	var top := maxi(max_value(attack.grade), 6 * attack.dice.size())
	if attack.kind == Attack.Kind.FACT:
		top = attack.top
	elif attack.top > 0:
		top = mini(top, attack.top)
	var seen: Array[int] = []
	var tiers: Array = []
	for tier in near_miss_tiers(attack):
		var kept: Array[int] = []
		for v in tier:
			if v < MIN_VALUE or v > top or v == a or (v < a) != below or seen.has(v):
				continue
			seen.append(v)
			kept.append(v)
		tiers.append(kept)
	return tiers


static func _count(tiers: Array) -> int:
	var n := 0
	for t in tiers:
		n += t.size()
	return n


## Takes `n` values, nearest tier first, shuffling within each tier.
static func _take(rng, tiers: Array, n: int) -> Array[int]:
	var out: Array[int] = []
	for t in tiers:
		if out.size() >= n:
			break
		var pool: Array[int] = t.duplicate()
		rng.shuffle(pool)
		out.append_array(pool.slice(0, n - out.size()))
	return out
