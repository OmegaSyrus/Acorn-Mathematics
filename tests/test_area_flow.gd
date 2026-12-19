## The steps after a crossing: door, boss duel, mini map (the miniboss step
## went on 2026-12-08).
extends "res://tests/support/test_case.gd"

const AreaFlow := preload("res://logic/path/area_flow.gd")
const Content := preload("res://logic/core/content.gd")
const SaveData := preload("res://logic/core/save_data.gd")


func test_every_door_leads_to_the_boss_then_the_map() -> bool:
	for w in Content.worlds():
		var area := Content.area(w["area"])
		check(AreaFlow.next_stage(area, "") == AreaFlow.BOSS, "%s: door -> boss" % w["id"])
		check(AreaFlow.next_stage(area, AreaFlow.BOSS) == AreaFlow.MAP, "%s: boss -> map" % w["id"])
	return true


## A save from before 2026-12-08 that stopped at the miniboss duel opens the
## boss, not a duel with nobody in it.
func test_an_old_saved_duel_opens_the_boss() -> bool:
	var area := Content.area("lava_scroll")
	check(AreaFlow.live_stage(area, AreaFlow.DUEL) == AreaFlow.BOSS, "old duel -> boss")
	check(AreaFlow.live_stage(area, AreaFlow.BOSS) == AreaFlow.BOSS, "boss stays boss")
	check(AreaFlow.live_stage({"id": "x", "miniboss": "m", "boss": "b"}, AreaFlow.DUEL) == AreaFlow.DUEL, "an area with a miniboss keeps it")
	return true


func test_missing_steps_are_skipped() -> bool:
	check(AreaFlow.next_stage({"id": "x", "boss": "b"}, "") == AreaFlow.BOSS, "no miniboss -> boss")
	check(AreaFlow.next_stage({"id": "x", "miniboss": "m"}, AreaFlow.DUEL) == AreaFlow.MAP, "no boss -> map")
	check(AreaFlow.next_stage({"id": "x"}, "") == AreaFlow.MAP, "neither -> map")
	return true


func test_save_follows_the_steps() -> bool:
	var area := Content.area("lava_scroll")
	var save := SaveData.new_profile("t")
	AreaFlow.enter(save, area, 1, AreaFlow.DUEL)
	check(AreaFlow.is_stage_run(save["run"]), "duel is saved")
	check(save["run"]["area"] == "lava_scroll" and save["run"]["grade"] == 1, "duel run %s" % [save["run"]])
	# survives the save file round trip
	var back := SaveData.from_text(SaveData.to_text(save), "t")
	check(AreaFlow.is_stage_run(back["run"]) and back["run"]["stage"] == AreaFlow.DUEL, "round trip %s" % [back["run"]])
	check(not AreaFlow.world_beaten(save, "lava_caves"), "not beaten before the boss")
	AreaFlow.enter(save, area, 1, AreaFlow.BOSS)
	check(save["run"]["stage"] == AreaFlow.BOSS, "boss is saved")
	AreaFlow.enter(save, area, 1, AreaFlow.MAP)
	check(save["run"] == null, "nothing to resume on the map")
	check(AreaFlow.world_beaten(save, "lava_caves"), "lava caves beaten")
	return true


func test_a_crossing_run_is_not_a_stage_run() -> bool:
	check(not AreaFlow.is_stage_run(null), "null")
	check(not AreaFlow.is_stage_run({"area": "lava_scroll", "seed": 5, "pos": 3}), "crossing run")
	return true


func test_only_lava_is_open_at_first() -> bool:
	var save := SaveData.new_profile("t")
	var worlds := Content.worlds()
	var open := []
	for i in worlds.size():
		if AreaFlow.world_open(save, worlds, i):
			open.append(worlds[i]["id"])
	check(open == ["lava_caves"], "open worlds %s" % [open])
	check(AreaFlow.unlocked_count(save, worlds) == 1, "only the first world unlocked")
	return true


## Terrence 2026-11-07: beating a world unlocks the next one on the map.
func test_beating_a_world_unlocks_the_next() -> bool:
	var save := SaveData.new_profile("t")
	var worlds := Content.worlds()
	var area := Content.area("lava_scroll")
	check(not AreaFlow.world_unlocked(save, worlds, 1), "Crystal Mines locked before the boss")
	AreaFlow.enter(save, area, 1, AreaFlow.MAP)
	check(AreaFlow.world_unlocked(save, worlds, 1), "Crystal Mines unlocked after the Lava boss")
	check(not AreaFlow.world_unlocked(save, worlds, 2), "the Bog still locked")
	check(AreaFlow.unlocked_count(save, worlds) == 2, "two unlocked")
	return true


## Terrence 2026-11-08: the Debug screen's "Map: all open" unlocks every world.
func test_debug_unlock_opens_every_built_world() -> bool:
	var save := SaveData.new_profile("t")
	var worlds := Content.worlds()
	save["debug_unlock"] = true
	check(AreaFlow.unlocked_count(save, worlds) == worlds.size(), "all unlocked")
	for i in worlds.size():
		check(AreaFlow.world_open(save, worlds, i) == worlds[i].has("area"), "built worlds open (%d)" % i)
	save["debug_unlock"] = false
	check(AreaFlow.unlocked_count(save, worlds) == 1, "off again: only the first")
	return true


## A world that isn't built yet can't be beaten, so the next built world
## opens once the last built one before it is beaten.
func test_unlock_looks_past_unbuilt_worlds() -> bool:
	var worlds := [{"id": "a", "area": "x"}, {"id": "b"}, {"id": "c", "area": "y"}]
	var save := SaveData.new_profile("t")
	check(not AreaFlow.world_unlocked(save, worlds, 2), "c locked before a is beaten")
	SaveData.add_mark(save, "a", 1)
	check(AreaFlow.world_unlocked(save, worlds, 2), "c opens after a, past unbuilt b")
	check(AreaFlow.world_open(save, worlds, 2) and not AreaFlow.world_open(save, worlds, 1), "b has no area to play")
	return true
