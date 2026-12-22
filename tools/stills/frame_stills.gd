## Stills of the world frames (Terrence 2026-12-21): in every world, a fight
## with its "Block!" box and the enemy's name box, the pair or miniboss duel,
## and the crossing at half size with the monsters' name boxes.
##   godot --path . res://tools/stills/frame_stills.tscn -- --out=/tmp/shots
extends Node2D

const SeededRng := preload("res://logic/core/rng.gd")
const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")

## name: [area, level id, a monster, a big monster, the miniboss]
const CASES := [
	["lava", "lava_scroll", 12, "surtling", "craggy", "lava_miniboss"],
	["crystal", "crystal_scroll", 22, "knocker", "gem_dwarf", "crystal_miniboss"],
	["bog", "bog_scroll", 32, "wispling", "tiddy_mun", "bog_miniboss"],
	["mushroom", "mushroom_scroll", 42, "pixie", "boggart", "mushroom_miniboss"],
	["space", "space_scroll", 52, "star_squirrel", "fenrir_pup", "space_miniboss"],
]

var out_dir := "/tmp"


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stage := Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	var levels := Content.levels()
	for c in CASES:
		for id in [c[3], c[4], c[5]]:
			var f := FightScreen.new()
			f.setup(SeededRng.new(78), 1, id, false, id.ends_with("miniboss"))
			stage.add_child(f)
			while not f.choice.active:
				await _frames(1)
			await _frames(10)
			f.bubble = "Block!"
			await _frames(2)
			_shot("%s-%s" % [c[0], id])
			f.queue_free()
			await _frames(2)
		var run := ScrollRun.new(Content.area(c[1]), levels[c[2]], 5 + c[2])
		var s := ScrollScreen.new()
		s.setup(run, {"gems": 6}, false)
		stage.add_child(s)
		await _frames(10)
		s.rolled.emit()
		while not s.choice.active:
			await _frames(1)
		await _frames(40)
		_shot(c[0] + "-crossing")
		s.queue_free()
		await _frames(2)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
