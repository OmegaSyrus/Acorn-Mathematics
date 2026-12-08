extends "res://tests/fight/fight_test_base.gd"
## Gate 2 (plan, Phase 2): the random bot beats a 3-heart monster in no more
## than 15% of fights and the perfect bot never loses. Same check for the
## duel. The pattern bots are reported so we can see the answer's position
## gives nothing away; they are held to the same 15% bar as random.

const Fight = preload("res://logic/fight/fight.gd")
const Duel = preload("res://logic/fight/duel.gd")
const Bots = preload("res://tests/fight/bots.gd")
const GradesLib = preload("res://logic/core/grades.gd")
const SeededRng = preload("res://logic/core/rng.gd")

const FIGHTS := 5000
const GATE_RANDOM_3_HEARTS := 0.15
const GATE_RANDOM_BOSS := 0.05
const GATE_85_BOSS := 0.70
const GRADES := [1, 2, 3, 4]


func test_gate_random_and_perfect_vs_3_heart_monster() -> bool:
	_run_bots("3-heart monster", func(rng, g): return Fight.new(rng, g, "blorp", 3), GATE_RANDOM_3_HEARTS)
	return true


func test_bots_vs_4_heart_monster() -> bool:
	_run_bots("4-heart monster", func(rng, g): return Fight.new(rng, g, "craggy", 4), 0.06)
	return true


func test_bots_vs_miniboss_duel() -> bool:
	_run_bots("miniboss duel", func(rng, g): return Duel.new(rng, g, "lava_miniboss"), GATE_RANDOM_3_HEARTS)
	return true


## The boss duel (2026-12-08, in place of the Match Bounce gates): the
## perfect bot always beats the boss, and guessing wins far less than against
## a miniboss (6 hearts to its 4). Every boss shares these rules (the world
## rule only changes how the dice show; test_duel_rules.gd checks each boss
## has 6 hearts), so one boss stands for all five.
func test_bots_vs_boss_duel() -> bool:
	_run_bots("boss duel", func(rng, g): return Duel.new(rng, g, "skeleton_dragon", Duel.BOSS_HEARTS), GATE_RANDOM_BOSS)
	return true


## A child who is right most of the time still beats the boss most tries:
## 85% right wins at least 70% of boss duels at every grade, and a little
## less often than against a miniboss (slightly harder, not a wall).
func test_85_percent_child_beats_the_boss_most_tries() -> bool:
	for g in GRADES:
		var mini := _rate_at(func(rng): return Duel.new(rng, g, "lava_miniboss"), 0.85, 300 + g)
		var boss := _rate_at(func(rng): return Duel.new(rng, g, "skeleton_dragon", Duel.BOSS_HEARTS), 0.85, 300 + g)
		notes.append("85%% child, %s: miniboss %.1f%%, boss %.1f%%" % [GradesLib.name_of(g), mini * 100.0, boss * 100.0])
		check(boss >= GATE_85_BOSS, "%s: 85%% child beat the boss %.1f%%, under %.0f%%" % [GradesLib.name_of(g), boss * 100.0, GATE_85_BOSS * 100.0])
		check(boss < mini, "%s: the boss is harder than the miniboss" % GradesLib.name_of(g))
	return true


func _rate_at(make: Callable, p_right: float, seed_value: int) -> float:
	var game_rng = SeededRng.new(seed_value)
	var bot_rng = SeededRng.new(seed_value + 50)
	var wins := 0
	for i in FIGHTS:
		var f = make.call(game_rng)
		while true:
			var right: bool = bot_rng.randi_range(0, 999) < int(p_right * 1000.0)
			var a = f.attack
			var pick: int = a.answer_index if right else (a.answer_index + 1 + bot_rng.randi_range(0, a.choices.size() - 2)) % a.choices.size()
			var out: Dictionary = f.choose(pick)
			if out.state == Fight.State.WON:
				wins += 1
				break
			if out.state == Fight.State.LOST:
				break
			f.next_exchange()
	return float(wins) / FIGHTS


func _run_bots(label: String, make: Callable, max_guess_rate: float) -> void:
	for g in GRADES:
		var line := "%s, %s:" % [label, GradesLib.name_of(g)]
		for bot in Bots.NAMES:
			var game_rng = SeededRng.new(7000 + g)
			var bot_rng = SeededRng.new(9000 + g)
			var wins := 0
			for i in FIGHTS:
				if Bots.play(make.call(game_rng, g), bot, bot_rng):
					wins += 1
			var rate := float(wins) / FIGHTS
			line += " %s %.1f%%" % [bot, rate * 100.0]
			if bot == "perfect":
				check(wins == FIGHTS, "%s: perfect bot lost %d fights" % [line, FIGHTS - wins])
			else:
				check(rate <= max_guess_rate, "%s %s bot won %.1f%%, over %.0f%%" % [label, bot, rate * 100.0, max_guess_rate * 100.0])
		notes.append(line)
