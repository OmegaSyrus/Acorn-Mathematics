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


func _ready() -> void:
	InputSetup.register()
	Engine.time_scale = 14.0
	AudioServer.playback_speed_scale = 4.0
	for foe in FOES:
		var screen := FightScreen.new()
		screen.setup(Rng.new(77), 2, foe, false, foe == "bog_miniboss")
		won = false
		screen.done.connect(func(success: bool) -> void: won = success)
		add_child(screen)
		var start := Time.get_ticks_msec()
		var turns := 0
		while not won and Time.get_ticks_msec() - start < 20000:
			await get_tree().process_frame
			if screen.choice.active:
				if screen.door_alpha >= 0.0:
					screen.choice._pick(0)
				else:
					screen.choice._pick(screen.fight.attack.answer_index)
					turns += 1
		var fx := screen.impact
		if not won or not fx.finish or fx.world != FOES[foe] or fx.streak != mini(turns, 5) \
				or fx.shake(screen._t) != Vector2.ZERO or not fx.recoil(screen._t).is_zero_approx():
			push_error("Impact failed for %s" % foe)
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
