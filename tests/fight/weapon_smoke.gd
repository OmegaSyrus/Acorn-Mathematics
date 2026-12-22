## godot --headless --path . res://tests/fight/weapon_smoke.tscn
## Use the shop's actual tap targets, then fight with the restored profile.
extends Node2D

const StoreScreen := preload("res://game/store_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const Rng := preload("res://logic/core/rng.gd")

var won := false
var saw_release := false


func _check_soundscape() -> bool:
	# Duck only the two voice bands, even when a number interrupts a line.
	Music.play_world("bog")
	Ellwynn._duck()
	await Music._duck_fade.finished
	if not is_equal_approx(Music._duck_db, 2.0):
		return false
	Ellwynn._duck(Ellwynn.ANSWER_DUCK_DB)
	await Music._duck_fade.finished
	if not is_equal_approx(Music._duck_db, 3.0) or Music._presence_high.gain >= 1.0 or Music._body_high.gain >= 1.0:
		return false
	if Music.player.volume_db != Music.VOLUME_DB or Music.ambience.volume_db != Music.AMBIENCE_DB:
		return false
	Ellwynn._unduck()
	await Music._duck_fade.finished
	for effect in [Music._body_low, Music._body_high, Music._presence_low, Music._presence_high]:
		if not is_equal_approx(effect.gain, 1.0):
			return false
	for world in Music.WORLDS:
		Music.play_world(world)
		var bed: AudioStream = Music.ambience.stream
		if not Music.ambience.playing or not bed.loop or bed.resource_path.get_file() != world + ".ogg":
			return false
		if Music.ambience.bus != Music.player.bus or Music.player.bus == &"Master":
			return false
		Music.pause()
		if not Music.ambience.stream_paused:
			return false
		Music.resume()
		if Music.ambience.stream_paused or Music.ambience.stream != bed:
			return false
		Music.play_boss(world)
		if Music.ambience.playing or Music.ambience.stream != null:
			return false
	Music.play_world("bog")
	Music.play_menu()
	Music.stop()
	return not Music.ambience.playing


func _preview(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/weapon-" + label + ".png")


func _pick(shop: StoreScreen, what: String, id: String) -> void:
	for i in shop.targets.size():
		if shop.targets[i].what == what and shop.targets[i].id == id:
			shop.choice._pick(i)
			return
	push_error("Missing shop target %s %s" % [what, id])
	get_tree().quit(1)


## Script the actual screens, including their heart rows and next-roll prompts.
func _fight(save: Dictionary, foe: String, answers: Array, hearts: int, final_hearts: int, preview_roll: int) -> bool:
	won = false
	var screen := FightScreen.new()
	screen.save = save
	var grade := 3 if save.weapon == "warhammer" else 1
	screen.setup(Rng.new(81), grade, foe, false, foe == "bog_miniboss", false, hearts)
	screen.done.connect(func(success: bool) -> void: won = success)
	add_child(screen)
	var start := Time.get_ticks_msec()
	var rolls := 0
	while not won and Time.get_ticks_msec() - start < 20000:
		await get_tree().process_frame
		if screen.release >= 0.40 and not saw_release:
			saw_release = true
			await _preview("healing")
			Engine.time_scale = 12.0
		if not screen.choice.active:
			continue
		if screen.door_alpha >= 0.0:
			screen.choice._pick(0)
			continue
		if rolls >= answers.size() or screen.shown_hero_hearts != screen.fight.hero_hearts:
			break
		if rolls == preview_roll:
			if save.weapon == "warhammer":
				# Worst case for the portrait is a missing-number equation.
				Ellwynn._set_mode("pop")
				Ellwynn.bubble = "Yay!"
				Ellwynn._slide = 1.0
				var portrait := Ellwynn.COMBAT_PORTRAIT
				if portrait.position.y - 5 <= screen.dice[0].position.y + 48 \
						or portrait.end.y >= screen.choice.rects[0].position.y:
					push_error("Portrait overlaps a die or an answer")
					get_tree().quit(1)
					return false
			await _preview(save.weapon)
			if save.weapon == "warhammer":
				Ellwynn._set_mode("off")
		var answer: int = screen.fight.attack.answer_index
		if save.weapon == "magic_staff" and save.staff_charge == 2:
			# Sample the short discharge at real speed, not between two
			# frames of the accelerated run on a slower renderer.
			Engine.time_scale = 1.0
		screen.choice._pick(answer if answers[rolls] else (answer + 1) % 4)
		rolls += 1
	var ok := won and rolls == answers.size() and screen.shown_hero_hearts == final_hearts
	ok = ok and screen.shown_monster_hearts == 0 and (not screen.is_duel or screen.shown_foe_hearts == [0, 0])
	screen.queue_free()
	await get_tree().process_frame
	if not ok:
		push_error("Unexpected result for %s after %d rolls" % [save.weapon, rolls])
	return ok


func _ready() -> void:
	preload("res://game/input_setup.gd").register()
	position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	if not await _check_soundscape():
		push_error("World ambience, pause, duck or boss transition failed")
		get_tree().quit(1)
		return
	var save := SaveData.new_profile("weapon_test")
	SaveData.add_gems(save, 25)
	var shop := StoreScreen.new()
	shop.persist = false
	shop.setup(save)
	add_child(shop)
	_pick(shop, "card", "robodragon")
	_pick(shop, "tab", "weapon")
	await get_tree().process_frame
	await _preview("shop")
	_pick(shop, "card", "acorn_shield")
	_pick(shop, "buy", "acorn_shield")
	if save.weapon != "acorn_shield" or save.gems != 15:
		push_error("Acorn Shield purchase failed")
		get_tree().quit(1)
		return
	_pick(shop, "card", "sword")
	if shop.selected != "sword" or save.gems != 15:
		push_error("First tap must only select")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	_pick(shop, "buy", "sword")
	var restored := SaveData.from_text(SaveData.to_text(save), "weapon_test")
	restored.erase("profile")  # The tutor must not write a profile to disk.
	_pick(shop, "card", "acorn_shield")
	if restored.weapon != "sword" or restored.gems != 0 or save.weapon != "acorn_shield":
		push_error("Buy, equip, restore or switch failed")
		get_tree().quit(1)
		return
	for id in ["bow", "warhammer", "frost_wand", "boomerang", "magic_staff"]:
		SaveData.add_gems(save, 30)
		_pick(shop, "card", id)
		_pick(shop, "buy", id)
		if save.weapon != id:
			push_error("Could not buy " + id)
			get_tree().quit(1)
			return
	shop.queue_free()
	Engine.time_scale = 12.0
	AudioServer.playback_speed_scale = 4.0
	var screen := FightScreen.new()
	screen.save = restored
	screen.setup(Rng.new(77), 1, "bog_miniboss", false, true)
	screen.done.connect(func(success: bool) -> void: won = success)
	add_child(screen)
	var start := Time.get_ticks_msec()
	var rolls := 0
	while not won and Time.get_ticks_msec() - start < 20000:
		await get_tree().process_frame
		if not screen.choice.active:
			continue
		if screen.door_alpha >= 0.0:
			screen.choice._pick(0)
			continue
		if screen.bubble != "Strike!" or screen.shown_hero_hearts != (3 if rolls == 0 else 2):
			push_error("Wrong sword prompt or heart row")
			get_tree().quit(1)
			return
		var answer: int = screen.fight.attack.answer_index
		if rolls == 0:
			await _preview("duel")
		screen.choice._pick((answer + 1) % 4 if rolls == 0 else answer)
		rolls += 1
	if not won or rolls != 5 or screen.shown_foe_hearts != [0, 0]:
		push_error("Expected one wrong strike and four hits against the pair")
		get_tree().quit(1)
		return
	screen.queue_free()
	save.erase("profile")
	for test in [
		["acorn_shield", "blorp", [true, true, true], 3, 3, 1],
		["bow", "bog_miniboss", [true, false, true, true, true, true], 3, 2, 1],
		["warhammer", "craggy", [true, true], 3, 3, 1],
		["frost_wand", "craggy", [true, true, false, true], 3, 3, 2],
		["boomerang", "blorp", [true, false, true], 3, 3, 1],
		["magic_staff", "blorp", [true, true], 2, 2, -1],
		["magic_staff", "blorp", [true, true], 2, 3, 0],
	]:
		save.weapon = test[0]
		if not await _fight(save, test[1], test[2], test[3], test[4], test[5]):
			get_tree().quit(1)
			return
	if not saw_release or save.staff_charge != 1:
		push_error("Staff release visible: %s, final charge: %d" % [saw_release, save.staff_charge])
		get_tree().quit(1)
		return
	for id in ["enemy_bog_miniboss", "enemy_blorp", "enemy_craggy", "hero_robodragon",
			"weapon_acorn_shield", "weapon_bow_draw", "weapon_bow", "weapon_frost_wand",
			"weapon_sword", "weapon_warhammer", "weapon_magic_staff", "weapon_boomerang", "buy", "equip"]:
		if not Beeper._last_take.has(id):
			push_error("Missing sound during shop and fights: " + id)
			get_tree().quit(1)
			return
	Ellwynn.stop_voice()
	Ellwynn.player.stream = null
	for player in Beeper.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	await get_tree().create_timer(0.5, true, false, true).timeout
	print("Weapons shop, all weapon fights, paired duel and staff carry passed")
	get_tree().quit(0)
