## Test the actual fight entrance at normal speed. Dummy audio can check cue
## order and completion. Audibility is checked separately on device speakers.
extends Node

const Finish := preload("res://tools/battery/finish.gd")
const Monsters := preload("res://logic/fight/monsters.gd")
const Rng := preload("res://logic/core/rng.gd")


class Entrance extends "res://game/fight/fight_screen.gd":
	var call_finished := false
	var voice_started := false
	var call_before_voice := false
	var winding_up := false

	func on_call_finished() -> void:
		call_finished = true

	func _open_voice() -> void:
		voice_started = true
		call_before_voice = call_finished
		super._open_voice()

	func _wind_up() -> void:
		winding_up = true
		await super._wind_up()


func _check(id: String) -> bool:
	var screen := Entrance.new()
	screen.setup(Rng.new(92), 2, id, false, Monsters.ROSTER[id].role in ["boss", "miniboss"])
	add_child(screen)
	var expected := "enemy_" + id + ".ogg"
	var calls := 0
	for player in Beeper.get_children():
		if player is AudioStreamPlayer and player.playing and player.stream.resource_path.get_file() == expected:
			calls += 1
			# A stopped or replaced stream does not emit finished.
			player.finished.connect(screen.on_call_finished, CONNECT_ONE_SHOT)
	var start := Time.get_ticks_msec()
	while not screen.winding_up and Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
	var ok := calls == 1 and screen.call_before_voice and screen.winding_up
	print("ok" if ok else "FAIL", " ", id, " calls=", calls, " finished_before_voice=",
			screen.call_before_voice, " voice=", screen.voice_started, " wind_up=", screen.winding_up,
			" elapsed_ms=", Time.get_ticks_msec() - start)
	screen.queue_free()
	Ellwynn.stop_voice()
	await get_tree().process_frame
	return ok


func _ready() -> void:
	preload("res://game/input_setup.gd").register()
	var failures := 0
	for id in Monsters.ROSTER:
		if not await _check(id):
			failures += 1
	print("Checked %d entrances, %d failures" % [Monsters.ROSTER.size(), failures])
	await Finish.quit(get_tree(), 1 if failures else 0)
