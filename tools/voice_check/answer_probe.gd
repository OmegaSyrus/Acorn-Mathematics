## Probe: a real wrong pick on the crossing and in a fight; logs what Ellwynn plays
## and (Phase 2) her count-on: each number in her bubble with the dots lit per die.
##   godot --headless --path . res://tools/voice_check/answer_probe.tscn
extends Node2D

const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const SeededRng := preload("res://logic/core/rng.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")


func _ready() -> void:
	InputSetup.register()
	var area := Content.area("lava_scroll")
	var run := ScrollRun.new(area, Content.grades()[1], 2)
	var s := ScrollScreen.new()
	s.setup(run, {"gems": 6}, false)
	add_child(s)
	await get_tree().create_timer(0.5).timeout
	s.rolled.emit()
	while not s.choice.active:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var p: Dictionary = s.run.problem
	var wrong: int = (int(p["answer_index"]) + 1) % p["choices"].size()
	print("answer=", p["answer"], " wrong pick=", wrong)
	var t0 := Time.get_ticks_msec()
	s.choice.picked.emit(wrong)
	var seen := false
	var said := []
	for i in 60:
		await get_tree().create_timer(0.1).timeout
		_note_count(said, s.dice)
		var clip := Ellwynn._cur_file.get_file().get_basename().to_lower()
		var number := clip.left(1) in ["a", "q"] and clip.substr(1).is_valid_int()
		if (number or clip.begins_with("answer-")) and not seen:
			seen = true
			print("answer line started at %.2f s: %s playing=%s mode=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, Ellwynn._cur_file, Ellwynn.player.playing, Ellwynn.mode])
		if seen:
			print("  %.1f playing=%s pos=%.2f vol=%.1f bus_mute=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, Ellwynn.player.playing, Ellwynn.player.get_playback_position(), Ellwynn.player.volume_db, AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice"))])
	if not seen or said.is_empty() or not said.back().begins_with(str(p["answer"]) + "["):
		push_error("Crossing count did not reach its answer")
	print("crossing seen=", seen, " last file=", Ellwynn._cur_file)
	print("crossing count (dice %s %s): %s" % [p["dice"], p["op"], " ".join(said)])
	s.queue_free()
	Ellwynn.stop_voice()
	for grade in [1, 2, 4]:
		var f := FightScreen.new()
		f.setup(SeededRng.new(78), grade, "blorp", false, false)
		add_child(f)
		while not f.choice.active:
			await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout
		var atk = f.fight.attack
		var t1 := Time.get_ticks_msec()
		Ellwynn._cur_file = ""
		f.choice.picked.emit((atk.answer_index + 1) % atk.choices.size())
		var got := ""
		var fsaid := []
		var reached := false
		var deadline := t1 + int((Ellwynn.ANSWER_DELAY + Ellwynn.COUNT_HOLD_S) * 1000)
		while Time.get_ticks_msec() < deadline:
			await get_tree().create_timer(0.05).timeout
			if is_instance_valid(f):
				_note_count(fsaid, f.dice)
			var file := Ellwynn._cur_file
			if Ellwynn.player.playing and Ellwynn.bubble.is_valid_int():
				if got == "":
					got = "%s at %.2f s" % [file, (Time.get_ticks_msec() - t1) / 1000.0]
				if file in [Ellwynn.answer_file(atk.answer), Ellwynn._number_file(atk.answer)]:
					reached = true
			if reached and not Ellwynn.is_counting():
				break
		if not reached or Ellwynn.is_counting():
			push_error("Fight grade %s did not finish saying %s" % [grade, atk.answer])
		print("fight grade ", grade, " answer=", atk.answer, " -> ", got if got != "" else "NOTHING PLAYED")
		print("  count (dice %s): %s" % [atk.dice, " ".join(fsaid)])
		f.queue_free()
		Ellwynn.stop_voice()
	get_tree().quit()


## Phase 2 count-on: each new bubble she shows, with the lit dots per die.
func _note_count(said: Array, dice: Array) -> void:
	var b: String = Ellwynn.bubble
	if b == "" or (not said.is_empty() and said[said.size() - 1].begins_with(b + "[")):
		return
	var lit := []
	for d in dice:
		if is_instance_valid(d) and d.visible:
			lit.append(d.lit.count(true))
	said.append("%s%s" % [b, lit])
