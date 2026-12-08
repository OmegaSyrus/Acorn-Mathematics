## Stills for the boss duel (2026-12-08: the Match Bounce boss left the
## levels; each crossing ends with a duel against its boss). For each world:
## the boss swinging, the flash gone dark (Crystal Mines, the Bog), and the
## bucket pouring after the win.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/stills/boss_duel_stills.tscn -- --out=/tmp/shots
extends Node2D

const SeededRng := preload("res://logic/core/rng.gd")
const Content := preload("res://logic/core/content.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const Duel := preload("res://logic/fight/duel.gd")
const InputSetup := preload("res://game/input_setup.gd")

var out_dir := "/tmp"
var stage: Node2D


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	stage = Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	for w in Content.worlds():
		await _boss(str(w["id"]), str(Content.area(w["area"])["boss"]))
	get_tree().quit()


func _boss(world: String, boss: String) -> void:
	var f := FightScreen.new()
	f.persist = false
	f.save = {"gems": 0, "currencies": {}, "owned": []}
	f.setup(SeededRng.new(78), 2, boss, false, true)
	f.set_bonus("first")
	stage.add_child(f)
	while not f.choice.active:
		await _frames(1)
	await _frames(20)
	_shot(world + "-boss")
	if f.fight.rule == "flash":
		await get_tree().create_timer(f.fight.flash_seconds() * FightScreen.SLOW + 0.8).timeout
		_shot(world + "-boss-dark")
	f.choice.active = false
	f._boss_won()
	await get_tree().create_timer(2.2).timeout
	_shot(world + "-boss-bucket")
	f.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
