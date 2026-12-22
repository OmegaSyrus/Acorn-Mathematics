## Clips of each shop weapon in a monster fight: the hero holding it ready,
## the weapon's answer art (game/ui/answer_art.gd) at rest and with its
## effect on, and the swing or shot. Frames go to --out as
## <weapon>-<hero>-NNN.png at 15 a second; tools/stills/weapon_clips.sh
## makes GIFs of them.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 30 res://tools/stills/weapon_stills.tscn -- --out=/tmp/weapons [--heroes=fox,turtle] [--weapons=sword,bow] [--fight] [--pack=FILE]
## --pack plays with a family's custom content (game/content_pack.gd), such
## as Acorn-Backend's tools/agent/grumpy-giant-mushroom.json.
extends Node2D

const SeededRng := preload("res://logic/core/rng.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const Fight := preload("res://logic/fight/fight.gd")
const InputSetup := preload("res://game/input_setup.gd")
const Look := preload("res://game/ui/look.gd")
const ContentPack := preload("res://game/content_pack.gd")

const WEAPONS := ["acorn_shield", "sword", "bow", "warhammer", "frost_wand", "magic_staff", "boomerang"]

var out_dir := "/tmp/weapons"
var heroes := ["fox"]
var weapons := WEAPONS.duplicate()
var stage: Node2D
var f: FightScreen
var frame := 0
var prefix := ""
## --fight: the fight's own bash and wrong-answer hit (full-body clips).
var real_fight := false


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		if arg.begins_with("--heroes="):
			heroes = Array(arg.substr(9).split(","))
		if arg.begins_with("--weapons="):
			weapons = Array(arg.substr(10).split(","))
		if arg == "--fight":
			real_fight = true
		if arg.begins_with("--pack="):
			var pack: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg.substr(7)))
			pack["v"] = int(pack["v"])
			ContentPack.receive({"active": {"id": "stills", "pack": pack}})
			ContentPack.commit()
	DirAccess.make_dir_recursive_absolute(out_dir)
	AudioServer.set_bus_mute(0, true)
	stage = Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	for h in heroes:
		for w in weapons:
			await _clip(w, h)
	get_tree().quit()


func _clip(weapon: String, hero: String) -> void:
	Look.hero_id = hero
	f = FightScreen.new()
	f.persist = false
	f.save = {"gems": 0, "currencies": {}, "owned": [weapon], "weapon": weapon, "taught": {}}
	f.setup(SeededRng.new(11), 1, "blorp")
	stage.add_child(f)
	f._refresh_content()
	f.tutor.visible = false  # no teaching hand in the clips
	# wait for the answers to show
	for i in 600:
		await get_tree().process_frame
		if f.choice.active:
			break
	prefix = "%s-%s" % [weapon, hero]
	frame = 0
	await _hold(18)  # ready, answers at rest
	if real_fight:
		# the fight's own moves: a right-answer attack, then a blow landing
		if weapon == "bow":
			f.fight.phase = Fight.Phase.SHOOT  # the arrow is on the string
			await _hold(14)
		f._bash()
		await _hold(36)
		f._hit()
		await _hold(36)
		f.queue_free()
		await get_tree().process_frame
		return
	match weapon:
		"acorn_shield":
			f.fight.phase = Fight.Phase.BASH
			f.fight.charge = 1
			await _hold(14)
			await _swing(false)
			f.fight.charge = 0
			await _hold(10)
			await _swing(false)
			f.fight.phase = Fight.Phase.BLOCK
		"sword":
			f.picked = 1
			f.slash_at = f._t
			await _hold(6)
			await _swing(false)
			f.picked = -1
		"bow":
			f.fight.phase = Fight.Phase.SHOOT
			await _hold(20)
			await _swing(true)
			f.fight.phase = Fight.Phase.DRAW
		"warhammer":
			f.fight.charge = 1
			await _hold(18)
			await _swing(false)
			f.fight.charge = 0
		"frost_wand":
			for c in [1.0, 2.0]:
				create_tween().tween_property(f, "shown_charge", c, 0.4)
				await _hold(10)
			await _swing(true)
			await _hold(6)
		"magic_staff":
			for c in [1.0, 2.0]:
				create_tween().tween_property(f, "shown_charge", c, 0.4)
				await _hold(8)
			await _swing(true)
		"boomerang":
			await _swing(true)
			f.fight.phase = Fight.Phase.BONUS
			await _hold(20)
			f.fight.phase = Fight.Phase.STRIKE
	await _hold(6)
	f.queue_free()
	await get_tree().process_frame


## The swing: up, a beat, and down; ranged weapons send their shot across.
func _swing(ranged: bool) -> void:
	f.swing_at = f._t
	create_tween().tween_property(f, "shield_up", 1.0, 0.15)
	if not ranged:
		# charge in and back, as the fight's bash does
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_property(f, "hero_dx", 230.0, 0.16)
		tw.tween_interval(0.2)
		tw.tween_property(f, "hero_dx", 0.0, 0.3)
	await _hold(3)
	if ranged:
		f.flight = 0.0
		create_tween().tween_property(f, "flight", 1.0 if f.weapon != "boomerang" else 2.0, 0.3 if f.weapon != "boomerang" else 0.6)
		await _hold(5 if f.weapon != "boomerang" else 10)
		f.flight = -1.0
	await _hold(4)
	create_tween().tween_property(f, "shield_up", 0.0, 0.25)
	await _hold(5)


## n frames at 15 a second (two engine frames each at 30).
func _hold(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out_dir.path_join("%s-%03d.png" % [prefix, frame]))
		frame += 1
