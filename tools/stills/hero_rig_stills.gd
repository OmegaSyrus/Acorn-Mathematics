## Stills of every shop hero in a monster fight holding the weapon in its grip
## hand (game/ui/rig.gd), at rest and raised to block. Checks the rig numbers
## by eye after new hero art lands.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/stills/hero_rig_stills.tscn -- --out=/tmp/shots [--monster=blorp]
extends Node2D

const SeededRng := preload("res://logic/core/rng.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")
const Look := preload("res://game/ui/look.gd")
const Store := preload("res://logic/core/store.gd")

var out_dir := "/tmp"
var monster := "blorp"
var stage: Node2D


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		if arg.begins_with("--monster="):
			monster = arg.substr(10)
	DirAccess.make_dir_recursive_absolute(out_dir)
	stage = Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	for it in Store.catalog().get("items", []):
		if str(it.get("kind", "")) == "hero":
			await _hero(str(it["id"]))
	get_tree().quit()


func _hero(id: String) -> void:
	Look.hero_id = id
	var f := FightScreen.new()
	f.persist = false
	f.save = {"gems": 0, "currencies": {}, "owned": []}
	f.setup(SeededRng.new(7), 1, monster)
	stage.add_child(f)
	f.hero_tex = Look.hero_texture(id)
	await _frames(30)
	_shot(id + "-rest")
	f.shield_up = 1.0
	await _frames(2)
	_shot(id + "-raised")
	f.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
