extends "res://tests/support/test_case.gd"
## The Debug fight switch (Phase 2 of the ship plan, 2026-11-28): monster
## fights ask the level's own math (the default since 2026-12-08), the ramp
## stage's own, or the step before's, and the play log notes which.

const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const PlayLog := preload("res://game/play_log.gd")


func test_switch_picks_the_fight_monsters_ask() -> bool:
	# the first level on the path whose own fight is not the step before's
	var lv := {}
	for l in Content.level_path(Content.levels()):
		if l["fight"] != l["monster_fight"]:
			lv = l
			break
	check(not lv.is_empty(), "some level's own fight differs from the step before's")
	var area_id := ""
	for w in Content.worlds():
		if w["id"] == lv["world"]:
			area_id = String(w["area"])
	var run := ScrollRun.new(Content.area(area_id), lv, 5)
	eq(run.fight_math, ScrollRun.FIGHTS_LEVEL, "the default asks the level's own")
	# walk past the warm-up so the stage is the level's own
	var k := 0
	while run.phase != ScrollRun.CLEARED and k < 6:
		if run.phase == ScrollRun.AWAIT_FIGHT:
			run.resolve_fight(true)
			continue
		run.roll()
		run.choose(int(run.problem["answer_index"]))
		k += 1
	var st := run.stage(maxi(0, run.rolls - 1))
	eq(run.fight_now(), lv["fight"], "default: the level's own fight")
	run.fight_math = ScrollRun.FIGHTS_STEP_BEFORE
	eq(run.fight_now(), st.get("monster_fight", st["fight"]), "step before: the stage's monster fight")
	run.fight_math = ScrollRun.FIGHTS_OWN
	eq(run.fight_now(), st["fight"], "own math: the stage's own fight")
	check(st["fight"] != st.get("monster_fight", st["fight"]), "%s: the two settings ask different fights" % lv["name"])
	return true


func test_setting_reads_safely_from_a_save() -> bool:
	eq(ScrollRun.fights_setting({}), ScrollRun.FIGHTS_LEVEL, "no setting: the level's own")
	eq(ScrollRun.fights_setting({"fight_math": "step_before"}), ScrollRun.FIGHTS_LEVEL, "the old key is ignored")
	eq(ScrollRun.fights_setting({"monster_math": "own"}), ScrollRun.FIGHTS_OWN, "own")
	eq(ScrollRun.fights_setting({"monster_math": "step_before"}), ScrollRun.FIGHTS_STEP_BEFORE, "step before")
	eq(ScrollRun.fights_setting({"monster_math": "junk"}), ScrollRun.FIGHTS_LEVEL, "unknown: the level's own")
	var v := ScrollRun.FIGHTS_LEVEL
	var seen := []
	for i in 3:
		seen.append(v)
		v = ScrollRun.next_fights_setting(v)
	eq(v, ScrollRun.FIGHTS_LEVEL, "the Debug button cycles back")
	eq(seen.size(), 3, "three settings")
	return true


## Terrence 2026-12-08: Crystal 1's crossing adds two dice, so its monsters
## (and its miniboss duel) add two dice too, from the first monster on; every
## monster on every level asks the same math as that level's duel.
func test_monsters_match_the_crossing_by_default() -> bool:
	var levels := Content.levels()
	var c1: Dictionary = levels[Content.level_id("crystal_mines", 1)]
	var area := Content.area("crystal_scroll")
	for s in area["steps"]:
		if s["type"] == "monster":
			eq(ScrollRun.monster_fight(area, c1, s["monster"], ScrollRun.FIGHTS_LEVEL), {"grade": 2, "top": 6},
					"Crystal 1 %s adds two dice to 6" % s["monster"])
	for lv in levels.values():
		var aid := ""
		for w in Content.worlds():
			if w["id"] == lv["world"] and w.has("area"):
				aid = String(w["area"])
		if aid == "":
			continue
		var ar := Content.area(aid)
		for s in ar["steps"]:
			if s["type"] == "monster":
				eq(ScrollRun.monster_fight(ar, lv, s["monster"], ScrollRun.fights_setting({})), lv["fight"],
						"%s %s asks the duel's math" % [lv["name"], s["monster"]])
	return true


func test_play_log_notes_the_switch() -> bool:
	var ctx := {"profile": "1", "world": "lava_caves", "level": 2, "level_id": 2, "fights": "own"}
	var e := PlayLog.event_entry(100, ctx, "run_start")
	eq(e.get("fights"), "own", "run line notes the setting")
	var a := PlayLog.answer_entry(100, ctx, "fight", {"q": "3 + 2 = ?"}, 5, 5, 1.0)
	eq(a.get("fights"), "own", "answer line notes the setting")
	return true
