extends "res://tests/support/test_case.gd"

const AreaFlow := preload("res://logic/path/area_flow.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const Content := preload("res://logic/core/content.gd")
const LevelGen := preload("res://logic/core/level_gen.gd")
const Rng := preload("res://logic/core/rng.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const Fight := preload("res://logic/fight/fight.gd")
const Duel := preload("res://logic/fight/duel.gd")
const PlayLog := preload("res://game/play_log.gd")
const Attack := preload("res://logic/fight/attack.gd")
const SchemaCheck := preload("res://tests/support/schema_check.gd")

# Crossing, miniboss, boss. Each entry names the operation, low/high
# group counts, maximum total, and whether matching dots start visible.
const RAMP := {
	17: [["mul",2,2,12,true], ["mul",3,3,18,true], ["mul",2,3,18,true]],
	27: [["mul",2,2,12,true], ["mul",2,2,12,true], ["mul",2,2,12,true]],
	37: [["mul",3,3,18,true], ["mul",3,3,18,true], ["mul",2,3,18,true]],
	47: [["mul",3,3,18,true], ["mul",3,3,18,true], ["mul",2,3,18,false]],
	57: [["mul",4,4,24,true], ["mul",4,4,24,true], ["mul",2,4,24,false]],
	18: [["mul",4,4,24,false], ["mul",2,4,24,false], ["factor",2,4,24,false]],
	28: [["mul",5,5,24,false], ["factor",2,5,24,false], ["mul",2,5,24,false]],
	38: [["mul",6,6,24,false], ["mul",2,6,24,false], ["factor",2,6,24,false]],
	48: [["factor",5,5,24,false], ["factor",2,5,24,false], ["factor",2,5,24,false]],
	58: [["factor",6,6,24,false], ["factor",2,6,24,false], ["factor",2,6,24,false]],
	19: [["div",2,2,24,true], ["div",2,2,24,true], ["div",2,2,24,true]],
	29: [["div",3,3,24,true], ["div",3,3,24,true], ["div",2,3,24,false]],
	39: [["div",4,4,24,true], ["div",4,4,24,true], ["div",2,4,24,false]],
	49: [["div",5,5,24,true], ["div",5,5,24,false], ["div",2,5,24,false]],
	59: [["div",6,6,24,true], ["div",6,6,24,false], ["div",2,6,24,false]],
	20: [["div",2,3,24,false], ["div",2,3,24,false], ["div",2,3,24,false]],
	30: [["div",2,4,24,false], ["div",2,4,24,false], ["div",2,4,24,false]],
	40: [["div",2,5,24,false], ["div",2,5,24,false], ["div",2,5,24,false]],
	50: [["div",2,6,24,false], ["div",2,6,24,false], ["div",2,6,24,false]],
	60: [["div",2,6,24,false], ["div",2,6,24,false], ["div",2,6,24,false]],
}
const SKILLS := {"mul": "multiply.within24", "factor": "missing_factor.within24", "div": "divide.within24"}


func _check_fact(p: Dictionary, want: Array, swap: bool) -> void:
	eq([p.op, p.dots], [want[0], want[4]], "operation and hints")
	check(p.face in range(1, 7) and p.groups in range(1, 7), "die-sized factors")
	check(p.groups in range(want[1], want[2] + 1) or (swap and p.face in range(2, 6)), "table")
	eq(p.groups * p.face, p.total, "equal groups")
	check(p.total <= want[3], "product cap")
	eq(p.answer, p.total if p.op == "mul" else p.face, "answer")
	eq(p.dice, [p.groups, p.face] if p.op == "mul" else [p.groups], "only known faces roll")


func test_crossings_and_all_three_fights() -> bool:
	var levels := Content.levels()
	var rng := Rng.new(864)
	for id in RAMP:
		var lv: Dictionary = levels[id]
		var expected := []
		var row: Array = RAMP[id][0]
		for g in range(row[1], row[2] + 1):
			for n in range(1, 7):
				var answer: int = n * g if row[0] == "mul" else n
				if n * g <= row[3] and not expected.has(answer):
					expected.append(answer)
		eq(LevelGen.answers(lv.move), expected, "%s achievable distances" % lv.name)
		for a in expected:
			_check_fact(LevelGen.generate_for(lv, rng, a, lv.move.max_answer), row, false)
		for stage in 3:
			var fg: Dictionary = [lv.fight, lv.miniboss.fight, lv.boss.fight][stage]
			var want: Array = RAMP[id][stage].duplicate()
			var swap: bool = id == 28 and stage == 2
			var seen := {}
			var f := Fight.new(rng, fg.grade, "blorp", 500)
			f.set_math(fg)
			eq(f.choice_style, Fight.ChoiceStyle.NUMERALS, "number shields")
			for k in 400:
				var atk = f.attack
				eq(atk.kind, Attack.Kind.FACT, "fact attack")
				eq(atk.fact.equal, id == 17 or (id in [37, 57] and stage == 0), "matching dice before factors")
				if lv.num == 10:
					var start := 5 if id == 60 and stage == 2 else 0
					want[0] = "mul" if k >= start and k % 2 == 1 else "div"
				_check_fact(atk.fact, want, swap)
				seen[atk.fact.groups] = true
				eq(atk.choices.size(), 4, "four shields")
				eq(atk.choices[atk.answer_index], atk.fact.answer, "right shield")
				for choice in atk.choices:
					check(choice > 0 and choice <= (want[3] if want[0] == "mul" else 6), "choice bounds")
					eq(atk.choices.count(choice), 1, "unique shields")
				f.choose(atk.answer_index)
				f.next_exchange()
			for group in range(want[1], want[2] + 1):
				check(seen.has(group), "%s stage %d includes %d" % [lv.name, stage, group])
			if swap:
				check(seen.has(1) and seen.has(6), "Crystal boss reverses factors")
	return true


func test_fenrir_compares_divisors_then_mixes() -> bool:
	var duel := Duel.new(Rng.new(71), 2, "fenrir", 6)
	duel.set_math(Content.levels()[60].boss.fight)
	for q in ["24 ÷ 4 = ?", "24 ÷ 6 = ?", "18 ÷ 3 = ?", "20 ÷ 5 = ?", "15 ÷ 3 = ?"]:
		eq(PlayLog.fight_shown(duel.attack, "block").q, q, "related facts")
		duel.choose(duel.attack.answer_index)
		duel.next_exchange()
	return true


func test_facts_report_the_displayed_operation() -> bool:
	var levels := Content.levels()
	var schema: Dictionary = JsonUtil.load_file("res://docs/contract/schemas/event.v2.schema.json")
	var ctx := {"dev": "d_0123456789abcdef", "profile": "p_0123456789ab", "seq": 1,
			"boot": 1, "mono_ms": 10, "fights": ScrollRun.FIGHTS_LEVEL}
	for id in RAMP:
		var lv: Dictionary = levels[id]
		var rng := Rng.new(id)
		for place in ["stone", "fight", "duel", "boss"]:
			var shown: Dictionary
			var p: Dictionary
			if place == "stone":
				p = LevelGen.generate_for(lv, rng, LevelGen.draw_answer(lv.move, rng), lv.move.max_answer)
				shown = PlayLog.stone_shown(p)
			else:
				var fg: Dictionary = {"fight": lv.fight, "duel": lv.miniboss.fight, "boss": lv.boss.fight}[place]
				var f := Fight.new(rng, fg.grade, "blorp", 2)
				f.set_math(fg)
				p = f.attack.fact
				shown = PlayLog.fight_shown(f.attack, "block")
			var line := PlayLog.answer_entry(123, ctx, place, shown, p.answer, p.answer, 1.0)
			eq(line.skill, SKILLS[p.op], "skill")
			eq(SchemaCheck.errors(line, schema), [], "event v2")
			var questions := {"mul": "%d × %d = ?" % [p.groups, p.face],
					"factor": "%d × ? = %d" % [p.groups, p.total],
					"div": "%d ÷ %d = ?" % [p.total, p.groups]}
			eq(line.q, questions[p.op], "question")
	return true


func test_old_and_new_saved_crossings_keep_their_distances() -> bool:
	var levels := Content.levels()
	var sources := [Content.levels(true), Content.levels(false, true), levels]
	for id in levels:
		var area := Content.area(Content.worlds().filter(func(w): return w.id == levels[id].world)[0].area)
		for source in sources:
			if levels[id].num > 6 and source != levels:
				continue
			var original := ScrollRun.new(area, source[id], 370 + id)
			var run := ScrollRun.new(area, levels[id], 1)
			for k in 8:
				var data := original.to_save()
				if source != levels:
					data.erase("layout_cv")
				run.restore(JsonUtil.normalize(JSON.parse_string(JSON.stringify(data))))
				if k == 4:
					run.restore(run.to_save())
				eq(run.answers, original.answers, "saved layout")
				eq(run.roll(), original.roll(), "same question after resume")
				run.choose(run.problem.answer_index)
				original.choose(original.problem.answer_index)
				while original.phase == ScrollRun.AWAIT_FIGHT:
					original.resolve_fight(true)
					run.resolve_fight(true)
			eq(run.phase, ScrollRun.CLEARED, "old and new runs finish")
			eq(run.to_save().get("fact_rolls", false), source[id].move.draw == "fact", "version survives saving")
	return true


func test_multiplication_to_division_and_replay() -> bool:
	var save := SaveData.new_profile("p_0123456789ab")
	var worlds := Content.worlds()
	for level in range(1, 11):
		check(AreaFlow.level_open(save, worlds, level), "level opens in turn")
		for w in worlds:
			var id := Content.level_id(w.id, level)
			AreaFlow.enter(save, Content.area(w.area), id, AreaFlow.MAP)
			save = SaveData.from_text(SaveData.to_text(save), save.profile)
			eq(AreaFlow.move_on_level(save, worlds, level, false),
					level + 1 if w.id == "space" and level < 10 else 0, "advance on completion")
			eq(AreaFlow.move_on_level(save, worlds, level, true), 0, "replay stays put")
	eq(AreaFlow.level_reached(save, worlds), 10, "division is the last pass")
	return true


func test_old_attempt_restarts_on_current_content() -> bool:
	var area := Content.area("space_scroll")
	var old := ScrollRun.new(area, Content.levels(true)[56], 73)
	var run := ScrollRun.new(area, Content.levels()[56], 1)
	var data := old.to_save()
	data.erase("layout_cv")
	run.restore(data)
	eq(run.stage(3).move.draw, "mix", "finish the existing layout")
	for i in ScrollRun.HERO_HEARTS:
		var p := run.roll()
		run.choose((p.answer_index + 1) % p.choices.size())
	eq(run.stage(3).move.constraint, "equal", "fresh attempt uses repeated addition")
	eq(run.to_save().layout_cv, 4, "save the new layout marker")
	return true
