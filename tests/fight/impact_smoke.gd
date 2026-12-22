## godot --headless --path . res://tests/fight/impact_smoke.tscn
## Drive the normal exchange loop, including the two-foe duel, without a profile.
extends Node

const FightScreen := preload("res://game/fight/fight_screen.gd")
const Rng := preload("res://logic/core/rng.gd")
const InputSetup := preload("res://game/input_setup.gd")
const FOES := {
	"blorp": "lava_caves", "knocker": "crystal_mines", "bog_miniboss": "bog",
	"pixie": "mushroom_forest", "star_squirrel": "space",
}

var won := false


func _book_sounds() -> bool:
	var reaction := preload("res://game/ui/book_reaction.gd").new()
	var themes := preload("res://game/ui/world_theme.gd").THEMES
	for world in themes:
		var theme: Dictionary = themes[world]
		for key in theme.monsters + [world]:
			var foe: String = theme.boss if key == world else key
			for id in ["enemy_" + foe, "book_" + key, "book_secret_" + world]:
				var previous := reaction._voice
				reaction.start(key, world, Vector2.ZERO)
				if previous != null and previous.playing:
					return false
				if reaction._clip == null or reaction._clip.resource_path.get_file() != id + ".ogg":
					return false
	reaction.reset()
	return true


func _ready() -> void:
	InputSetup.register()
	if not _book_sounds():
		push_error("Book call, original reaction or secret failed")
		get_tree().quit(1)
		return
	Beeper._last_take.clear()
	Engine.time_scale = 14.0
	AudioServer.playback_speed_scale = 4.0
	# The streak now carries from one fight to the next, including duels.
	var turns := 0
	for foe in FOES:
		var screen := FightScreen.new()
		screen.setup(Rng.new(77), 2, foe, false, foe == "bog_miniboss")
		won = false
		screen.done.connect(func(success: bool) -> void: won = success)
		add_child(screen)
		var start := Time.get_ticks_msec()
		while not won and Time.get_ticks_msec() - start < 20000:
			await get_tree().process_frame
			if screen.choice.active:
				if screen.door_alpha >= 0.0:
					screen.choice._pick(0)
				else:
					screen.choice._pick(screen.fight.attack.answer_index)
					turns += 1
		if not Beeper._last_take.has("enemy_" + foe) or not Beeper._last_take.has("weapon_basic_shield"):
			push_error("Missing fight call or shield block for " + foe)
			get_tree().quit(1)
			return
		var fx := screen.impact
		if not won or not fx.finish or fx.world != FOES[foe] or fx.streak != mini(turns, 5) \
				or fx.shake(screen._t) != Vector2.ZERO or not fx.recoil(screen._t).is_zero_approx():
			push_error("Impact failed for %s, streak %d after %d correct turns" % [foe, fx.streak, turns])
			get_tree().quit(1)
			return
		fx.answer(false)
		if fx.streak != 0:
			get_tree().quit(1)
			return
		screen.queue_free()
		await get_tree().process_frame
	Ellwynn.stop_voice()
	for player in Beeper.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	# Let the dummy audio driver release the last streams before exiting.
	await get_tree().create_timer(0.5, true, false, true).timeout
	print("Shield impact smoke OK, five worlds including the paired duel")
	get_tree().quit(0)
