## Level 2 follows Terrence's Difficulty Ramp sheet (2026-12-14): green
## dice (positive) minus one red die (negative), answers at least 1, in the
## crossing, its monsters, the miniboss and the boss of every world.
extends "res://tests/support/test_case.gd"

const Content := preload("res://logic/core/content.gd")
const LevelGen := preload("res://logic/core/level_gen.gd")
const Rng := preload("res://logic/core/rng.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const Fight := preload("res://logic/fight/fight.gd")
const Duel := preload("res://logic/fight/duel.gd")
const Attack := preload("res://logic/fight/attack.gd")
const LevelLook := preload("res://logic/fight/level_look.gd")
const ResultDice := preload("res://game/ui/result_dice.gd")

## id: [crossing, miniboss, boss], each [green dice, green max, red max].
const SHEET := {
	12: [[1, 4, 3], [1, 5, 3], [1, 5, 4]],
	22: [[1, 6, 3], [1, 6, 4], [1, 6, 5]],
	32: [[2, 4, 3], [2, 5, 3], [2, 5, 4]],
	42: [[2, 6, 3], [2, 6, 4], [2, 6, 5]],
	52: [[3, 4, 3], [3, 5, 3], [3, 6, 5]],
}


func _check_dice(dice: Array, want: Array, answer: int, what: String) -> void:
	var n: int = want[0]
	if dice.size() != n + 1:
		failures.append("%s: %d dice, want %d green + 1 red" % [what, dice.size(), n])
		return
	var green := 0
	for i in n:
		check(dice[i] >= 1 and dice[i] <= want[1], "%s: green die %d over %d" % [what, dice[i], want[1]])
		green += dice[i]
	var red: int = dice[n]
	check(red >= 1 and red <= want[2], "%s: red die %d not 1 to %d" % [what, red, want[2]])
	check(green - red == answer, "%s: %s reads %d, answer %d" % [what, str(dice), green - red, answer])
	check(answer >= 1, "%s: answer %d below 1" % [what, answer])


func test_crossings_follow_the_sheet() -> bool:
	var levels := Content.levels()
	for id in SHEET:
		var lv: Dictionary = levels[id]
		var want: Array = SHEET[id][0]
		var move: Dictionary = lv["move"]
		var rng := Rng.new(700 + id)
		var seen_answers := {}
		for k in 400:
			var a := LevelGen.draw_answer(move, rng)
			var p := LevelGen.generate_for(lv, rng, a, int(move["max_answer"]))
			check(bool(p.get("signed", false)), "%s roll is signed" % lv["name"])
			eq(p["signs"], "+".repeat(want[0]) + "-", "%s signs" % lv["name"])
			_check_dice(p["dice"], want, a, lv["name"] + " crossing")
			seen_answers[a] = true
		# every answer the dice allow comes up (Lava 2: 1 to 3)
		for a in range(1, want[0] * want[1]):
			check(seen_answers.has(a), "%s crossing never asks %d" % [lv["name"], a])
	return true


func _fight_check(f, want: Array, what: String) -> void:
	for k in 150:
		var atk = f.attack
		check(atk.kind == Attack.Kind.PLUS_MINUS, what + ": a take-away swing")
		_check_dice(Array(atk.dice), want, atk.answer, what)
		check(atk.choices.size() == 4 and atk.choices.has(atk.answer), what + ": four choices with the answer")
		f.choose(atk.answer_index)
		if f.is_over():
			if not (f is Duel):
				return
			f.restart()
			continue
		f.next_exchange()


func test_fights_follow_the_sheet() -> bool:
	var levels := Content.levels()
	for id in SHEET:
		var lv: Dictionary = levels[id]
		# crossing monsters ask the crossing's math
		var mon := Fight.new(Rng.new(id), 2, "blorp", 99)
		mon.set_math(ScrollRun.fight_at(lv, 999, ScrollRun.FIGHTS_LEVEL))
		_fight_check(mon, SHEET[id][0], lv["name"] + " monster")
		var mini := Duel.new(Rng.new(id + 1), 2, "lava_miniboss", 99)
		mini.set_math(LevelLook.miniboss_fight(lv, lv["fight"]))
		_fight_check(mini, SHEET[id][1], lv["name"] + " miniboss")
		var boss := Duel.new(Rng.new(id + 2), 2, "skeleton_dragon", 99)
		boss.set_math(LevelLook.boss_fight(lv, lv["fight"]))
		_fight_check(boss, SHEET[id][2], lv["name"] + " boss")
	return true


## No rule turns a Level 2 die into a numeral or counts on from it.
func test_duels_show_pips() -> bool:
	var levels := Content.levels()
	for id in [42, 52]:
		eq(str(levels[id].get("rule", "")), "total", "%d miniboss shows dots" % id)
		eq(str(levels[id]["boss"].get("rule", "")), "total", "%d boss shows dots" % id)
	return true


func test_result_dice_faces() -> bool:
	eq(ResultDice.faces(0), [], "nothing at 0")
	eq(ResultDice.faces(-2), [], "nothing below 0")
	eq(ResultDice.faces(4), [4], "one die")
	eq(ResultDice.faces(8), [6, 2], "sixes first")
	eq(ResultDice.faces(17), [6, 6, 5], "Space's boss")
	eq(ResultDice.slots(12), 2, "two dice for 12")
	eq(ResultDice.slots(18), 3, "three for 18")
	var lay := ResultDice.row_layout(4, 2, 292.0, 696.0)
	check(float(lay["xs"][0]) - 48.0 * float(lay["scale"]) >= 292.0, "first die inside the tray")
	check(float(lay["res"]) + float(lay["gap"]) + 48.0 * float(lay["scale"]) <= 696.0, "last result die inside the tray")
	return true
