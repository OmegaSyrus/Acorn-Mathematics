extends "res://tests/fight/fight_test_base.gd"
## Phase 0 (2026-11-16): each miniboss has a rule of its own
## (logic/fight/duel.gd). The math stays the level's; the rules change how
## the dice show, and the Bog's pair splits the miniboss's hearts between
## two foes who take turns.

const Fight = preload("res://logic/fight/fight.gd")
const Duel = preload("res://logic/fight/duel.gd")
const Attack = preload("res://logic/fight/attack.gd")
const Monsters = preload("res://logic/fight/monsters.gd")
const Bots = preload("res://tests/fight/bots.gd")
const SeededRng = preload("res://logic/core/rng.gd")
const Content = preload("res://logic/core/content.gd")

const SPROUT := 2
const SAPLING := 3


## Every world's miniboss has a rule, and no two share one. (They no longer
## stand in a crossing since 2026-12-08, but their rules live on in the
## bosses, below.)
func test_every_miniboss_has_its_own_rule() -> bool:
	var seen := []
	for mb in ["lava_miniboss", "crystal_miniboss", "bog_miniboss", "mushroom_miniboss", "space_miniboss"]:
		check(Duel.RULES.has(mb), "%s has a rule" % mb)
		var r := Duel.rule_of(mb)
		check(not seen.has(r), "%s's rule %s is its own" % [mb, r])
		seen.append(r)
		check(Duel.OPENERS.has(r), "rule %s has an opener" % r)
	return true


## How each rule shows the dice, for two dice and for one.
func test_die_faces_by_rule() -> bool:
	var want := {
		"lava_miniboss": [Duel.PIPS, Duel.PIPS],
		"crystal_miniboss": [Duel.FLASH, Duel.FLASH],
		"bog_miniboss": [Duel.PIPS, Duel.PIPS],
		"mushroom_miniboss": [Duel.NUMERAL, Duel.PIPS],
		"space_miniboss": [Duel.NUMERAL, Duel.NUMERAL],
	}
	for mb in want:
		var d = Duel.new(SeededRng.new(3), SPROUT, mb)
		check(d.attack.dice.size() == 2, "%s swings two dice at Sprout" % mb)
		check([d.die_face(0), d.die_face(1)] == want[mb], "%s shows %s" % [mb, str([d.die_face(0), d.die_face(1)])])
		# one die: a numeral against numeral shields would only be matching
		var one = Duel.new(SeededRng.new(3), 1, mb)
		check(one.attack.dice.size() == 1, "%s swings one die at Acorn" % mb)
		check(one.die_face(0) != Duel.NUMERAL, "%s shows dots for a single die" % mb)
	# Sapling (a die and a target): the written rules write the die
	var sap = Duel.new(SeededRng.new(4), SAPLING, "space_miniboss")
	check(sap.attack.kind == Attack.Kind.DIE_AND_TARGET, "Sapling swing")
	check(sap.die_face(0) == Duel.NUMERAL and sap.target_as_numeral(), "Ratatoskr writes 4 + ? = 7")
	return true


## The pair: hearts add up to the miniboss's, a bash hits the foe who just
## swung, the turn passes after each bash, and both must fall.
func test_pair_takes_turns_and_both_must_fall() -> bool:
	var d = Duel.new(SeededRng.new(11), SPROUT, "bog_miniboss")
	check(d.foes.size() == 2, "two foes")
	var total := 0
	for f in d.foes:
		total += int(f["hearts"])
	check(total == Monsters.hearts_of("bog_miniboss"), "the pair's hearts add up to %d" % total)
	check(d.foe == 0 and d.phase == Fight.Phase.BLOCK, "the king swings first")
	# king swings, blocked; hero bashes the king
	d.choose(d.attack.answer_index)
	d.next_exchange()
	var out: Dictionary = d.choose(d.attack.answer_index)
	check(out["foe"] == 0 and int(d.foes[0]["hearts"]) == 1, "the bash hit the king")
	d.next_exchange()
	check(d.foe == 1, "then the queen's turn")
	# a wrong bash misses the queen and costs nobody a heart
	d.choose(d.attack.answer_index)
	d.next_exchange()
	d.choose((d.attack.answer_index + 1) % 4)
	check(int(d.foes[1]["hearts"]) == 2, "a missed bash leaves the queen")
	d.next_exchange()
	check(d.foe == 0, "back to the king")
	# play the rest right: the king falls first, then the queen alone
	var guard := 0
	while not d.is_over() and guard < 50:
		guard += 1
		out = d.choose(d.attack.answer_index)
		if d.is_over():
			break
		d.next_exchange()
		if int(d.foes[0]["hearts"]) <= 0:
			check(d.foe == 1 or d.phase == Fight.Phase.BASH, "a fallen king never swings again")
	check(d.state == Fight.State.WON, "won the duel")
	check(int(d.foes[0]["hearts"]) == 0 and int(d.foes[1]["hearts"]) == 0, "both foes are out")
	check(d.monster_hearts == 0, "and the duel's hearts with them")
	d.restart()
	check(d.foe == 0 and int(d.foes[0]["hearts"]) == 2 and int(d.foes[1]["hearts"]) == 2, "a rematch brings both back")
	return true


## The rules never make a duel easier to guess or impossible to win: the
## same bots as gate 2 for every miniboss.
func test_bots_vs_every_miniboss() -> bool:
	for mb in Duel.RULES:
		for g in [1, 2, 3, 4]:
			var line := "%s, grade %d:" % [mb, g]
			for bot in ["perfect", "random"]:
				var game_rng = SeededRng.new(7100 + g)
				var bot_rng = SeededRng.new(9100 + g)
				var wins := 0
				var n := 1500
				for i in n:
					if Bots.play(Duel.new(game_rng, g, mb), bot, bot_rng):
						wins += 1
				var rate := float(wins) / n
				line += " %s %.1f%%" % [bot, rate * 100.0]
				if bot == "perfect":
					check(wins == n, "%s perfect bot lost %d" % [line, n - wins])
				else:
					check(rate <= 0.15, "%s random bot won %.1f%%" % [line, rate * 100.0])
			notes.append(line)
	return true


## The boss duel (Terrence 2026-12-08): every world's boss (its area file) is
## a duel with its world's miniboss rule, played a step harder: 6 hearts to
## the miniboss's 4, the hero's 3 as ever, a quicker flash. Jenny Greenteeth
## has no partner, so she plays the flash in place of the pair. Losing
## restarts the duel; the math is the level's own.
func test_every_boss_duels_with_its_worlds_rule() -> bool:
	var want := {
		"lava_caves": "total", "crystal_mines": "flash", "bog": "flash",
		"mushroom_forest": "count_on", "space": "numerals",
	}
	for w in Content.worlds():
		var boss: String = Content.area(w["area"])["boss"]
		check(Duel.BOSSES.has(boss), "%s is a boss" % boss)
		var d = Duel.new(SeededRng.new(21), SPROUT, boss, Monsters.hearts_of(boss))
		check(d.is_boss, "%s duel is a boss duel" % boss)
		check(d.rule == want[w["id"]], "%s plays %s (got %s)" % [boss, want[w["id"]], d.rule])
		check(d.foes.is_empty(), "%s fights alone" % boss)
		check(d.monster_hearts == Duel.BOSS_HEARTS and d.monster_hearts > Duel.MINIBOSS_HEARTS,
				"%s has %d hearts" % [boss, d.monster_hearts])
		check(d.hero_hearts == Fight.HERO_HEARTS, "the hero brings 3 hearts")
		check(d.on_loss == Fight.OnLoss.RESTART_DUEL, "losing to %s starts the duel over" % boss)
		check(d.choice_style == Fight.ChoiceStyle.NUMERALS, "%s is answered with numerals" % boss)
	var mini = Duel.new(SeededRng.new(1), SPROUT, "crystal_miniboss")
	var king = Duel.new(SeededRng.new(1), SPROUT, "knocker_king")
	check(king.flash_seconds() < mini.flash_seconds(), "the Knocker King's flash is quicker than the Lantern Lord's")
	check(not mini.is_boss, "a miniboss is not a boss")
	return true


## A lost boss duel starts over with full hearts on both sides.
func test_boss_restart_gives_full_hearts() -> bool:
	var d = Duel.new(SeededRng.new(5), SPROUT, "skeleton_dragon", Monsters.hearts_of("skeleton_dragon"))
	for k in 50:
		var out: Dictionary = d.choose((d.attack.answer_index + 1) % d.attack.choices.size())
		if out["state"] != Fight.State.RESOLVING:
			break
		d.next_exchange()
	check(d.state == Fight.State.LOST, "all wrong loses")
	d.restart()
	check(d.hero_hearts == 3 and d.monster_hearts == 6 and d.state != Fight.State.LOST, "fresh boss duel")
	return true
