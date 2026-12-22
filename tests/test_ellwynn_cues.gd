## Phase 3 voice cues: the cue list, the drop-in names, fallbacks and the
## taught-once marks (game/ellwynn.gd, content/ellwynn_cues.json).
extends "res://tests/support/test_case.gd"

const EllwynnScript := preload("res://game/ellwynn.gd")
const SaveData := preload("res://logic/core/save_data.gd")


func _ellwynn() -> Node:
	var e: Node = EllwynnScript.new()
	e._ready()  # not in a tree: the runner has none yet
	return e


func test_cue_list_matches_sheet() -> bool:
	var e := _ellwynn()
	var basic := 0
	for id in e.cues:
		var c: Dictionary = e.cues[id]
		check(String(c["fallback"]) in ["placeholder", "quiet"], "%s recorded or quiet" % id)
		if c["need"] == "basic":
			basic += 1
	for id in ["K1", "M1", "T1", "T15", "P1", "P13", "W5", "N11", "C3", "F7", "D8", "D9", "D10",
			"B1-lava", "B2-space", "B4", "H7", "R3", "L5", "S3"]:
		check(e.cues.has(id), "sheet cue %s listed" % id)
	check(basic > 60, "basic cues %d" % basic)
	e.free()
	return true


func test_aliases() -> bool:
	var e := _ellwynn()
	eq([e.resolve("intro"), e.resolve("welcome"), e.resolve("play"), e.resolve("shop"),
			e.resolve("enemy"), e.resolve("chest"), e.resolve("count_then"),
			e.resolve("count_back_then"), e.resolve("count_quiet"), e.resolve("T3")],
			["M1", "M2", "M3", "M5", "F5", "C5", "H3", "H4", "H7", "T3"], "old names map to sheet ids")
	eq(EllwynnScript.world_cue("B2", "mushroom_forest"), "B2-mushroom", "world cue")
	eq(EllwynnScript.world_cue("B1", "lava_caves"), "B1-lava", "world cue lava")
	e.free()
	return true


## Files are matched by id, any case, with _2, _3 ... as more takes; the
## numbers A/Q override the answer takes.
func test_drop_in_names() -> bool:
	var e := _ellwynn()
	var f1 := "res://audio/voice/ellwynn/answer-1.mp3"
	var f2 := "res://audio/voice/ellwynn/answer-2.mp3"
	e.drop_files = {"p3": f1, "p3_2": f2, "m1": f1, "m1_3": f2, "a5": f2, "q4": f1}
	eq(e.lines_for("P3").map(func(l): return l["file"]), [f1, f2], "P3 two takes")
	eq(e.lines_for("intro").map(func(l): return l["file"]), [f1, f2], "intro by alias, in order")
	check(e.has_line("P3") and not e.has_line("P4"), "has_line")
	eq(e.answer_file(5), f2, "A5 replaces answer-5")
	eq(e.answer_file(6), "res://audio/voice/ellwynn/answer-6.mp3", "answer-6 kept")
	eq(e._number_file(4), f1, "Q4 is the plain count take")
	eq(e._number_file(6), e.answer_file(6), "no Q6: counting uses A6")
	e.free()
	return true


func test_scan_is_case_blind() -> bool:
	var e := _ellwynn()
	e.scan_drop_folder("res://audio/voice/ellwynn/")
	check(e.drop_files.has("answer-3"), "scan finds imported files")
	check(not e.drop_files.has("readme"), "only audio")
	e.free()
	return true


func test_fallbacks() -> bool:
	var e := _ellwynn()
	e.drop_files = {}
	check(e.cue_play("M2"), "welcome falls back to a placeholder")
	e.stop_voice()
	check(not e.cue_play("H3"), "count_then stays quiet")
	check(not e.cue_play("P3"), "an unrecorded prompt stays quiet")
	check(not e.prompt("T9"), "the first monster tutorial waits for an Ellwynn recording")
	check(not e.replay_prompt(), "replaying the tutorial is quiet too")
	e.drop_files["t9"] = e.answer_file(1)
	check(e.replay_prompt(), "the tutorial plays once a recording exists")
	eq(e._cur_file, e.answer_file(1), "the assigned recording plays")
	e.stop_voice()
	e.free()
	return true


func test_teach_once_per_child() -> bool:
	var e := _ellwynn()
	var a := SaveData.new_profile("t_a")
	a.erase("profile")  # no file write in the test
	var b := {}
	check(not e.was_taught("T2", a), "not yet")
	e.teach("T2", a)
	check(e.was_taught("T2", a), "marked")
	check(not e.teach("T2", a), "second time does nothing")
	check(not e.was_taught("T2", b), "another child still gets it")
	eq(e.last_prompt, "T2", "a taught line is the prompt to replay")
	e.stop_voice()
	e.free()
	return true


func test_taught_merges() -> bool:
	var one := SaveData.new_profile("p")
	one["taught"] = {"T1": true}
	var two := SaveData.new_profile("p")
	two["taught"] = {"T2": true}
	var out := SaveData.merge([{"saved_at": 1, "save": one}, {"saved_at": 2, "save": two}], "p")
	eq(out.get("taught", {}), {"T1": true, "T2": true}, "taught is a union")
	return true


func test_cheer_curve_is_symmetric_and_tracks_six_answers() -> bool:
	var e := _ellwynn()
	var save := {"profile": "a"}
	e.use_save(save)
	check(is_equal_approx(e.cheer_chance(), 1.0 / 7.0), "neutral start")
	for i in 6:
		e._record_answer(false)
	check(is_equal_approx(e.cheer_chance(), 0.25), "encourage the first recovery")
	var rates := [e.cheer_chance()]
	for i in 6:
		e._record_answer(true)
		rates.append(e.cheer_chance())
	check(is_equal_approx(rates[3], 1.0 / 7.0), "mixed window")
	for i in 3:
		check(rates[i] > rates[i + 1] and is_equal_approx(rates[i], rates[6 - i]), "smooth symmetric curve")
	e.use_save(save)
	check(is_equal_approx(e.cheer_chance(), 0.25), "keep the streak between screens")
	save.profile = "b"
	e.use_save(save)
	check(is_equal_approx(e.cheer_chance(), 1.0 / 7.0), "new player starts neutral")
	e.free()
	return true


func test_cheer_on_recovery_and_success_always_follows_the_number() -> bool:
	var e := _ellwynn()
	e.drop_files = {}
	e.rng.seed = 725
	for correct in [0, 3, 6]:
		var cheers := 0
		for trial in 2000:
			for i in 6:
				e._record_answer(i < correct)
			# Measure the probability on eligible answers, without a prior bark.
			e._spacing = e.VoiceTurns.new()
			e.say_right(3)
			check(e.player.stream.resource_path == e.answer_file(3), "number first")
			if not e._queue.is_empty():
				cheers += 1
			e.stop_voice()
		var expected := 1.0 / 7.0 if correct == 3 else 0.25
		check(absf(cheers / 2000.0 - expected) < 0.03, "%d correct before this answer: %d cheers" % [correct, cheers])
	e.free()
	return true


func test_installed_recordings_and_mouth_tracks() -> bool:
	var e := _ellwynn()
	var manifest: Dictionary = JsonUtil.load_file("res://tools/voice/production.json")
	var seen := {}
	for entry in manifest.recordings:
		var path := "res://" + String(entry.target)
		check(not seen.has(path), "unique file " + path)
		seen[path] = true
		if path.begins_with(e.DROP_DIR):
			eq(e.drop_files.get(entry.id.to_lower()), path, "Godot found " + path)
		var stream = load(path)
		if stream == null:
			check(false, "missing " + path)
			continue
		var frames: String = e.mouth_tracks.get(path, "")
		check(frames.contains("2") and absf(frames.length() / e.mouth_fps - stream.get_length()) < 0.15,
				"mouth matches " + path)
	for n in 25:
		eq(e.answer_file(n).get_file(), "A%d.mp3" % n, "cheerful answer")
		eq(e._number_file(n).get_file(), "Q%d.mp3" % n, "plain count")
	for cue in ["F4", "H1"]:
		var fits := false
		for line in e.lines_for(cue):
			fits = fits or load(line.file).get_length() <= e.ANSWER_DELAY - 0.1
		check(fits, "a short reaction fits before the answer for " + cue)
	e.free()
	return true


func test_quiet_prompts_still_replay_and_lessons_still_play() -> bool:
	var e := _ellwynn()
	e.event_line("F1")
	check(e.is_talking(), "first battle line plays")
	e.stop_voice()
	e.routine_prompt("P7")
	check(not e.is_talking() and e.last_prompt == "P7", "skip routine prompt but keep for replay")
	check(e.replay_prompt() and e.is_talking(), "a requested prompt bypasses spacing")
	e.stop_voice()
	e.event_line("F3")
	check(not e.is_talking(), "an optional block reaction waits")
	e.event_line("D9")
	check(e._cur_file.ends_with("/D9.mp3"), "miniboss introduction still plays")
	e.stop_voice()
	e.event_line("D4")
	check(e._cur_file.ends_with("/D4.mp3"), "lesson still plays")
	e.free()
	return true
