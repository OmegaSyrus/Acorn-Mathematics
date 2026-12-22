## Stills of the Go button in its world frame (Terrence 2026-12-22): in
## every world, a crossing with a stone picked and a fight with a shield
## picked.
##   godot --path . res://tools/stills/go_button_stills.tscn -- --out=/tmp/shots
extends Node2D

const SeededRng := preload("res://logic/core/rng.gd")
const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")

## name: [area, level id, a monster]
const CASES := [
	["lava", "lava_scroll", 12, "surtling"],
	["crystal", "crystal_scroll", 22, "knocker"],
	["bog", "bog_scroll", 32, "wispling"],
	["mushroom", "mushroom_scroll", 42, "pixie"],
	["space", "space_scroll", 52, "star_squirrel"],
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
		var f := FightScreen.new()
		f.setup(SeededRng.new(78), 1, c[3], false, false)
		stage.add_child(f)
		while not f.choice.active:
			await _frames(1)
		await _frames(10)
		f.choice._select(mini(1, f.choice.rects.size() - 1))
		await _frames(2)
		_shot("%s-fight-go" % c[0])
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
		s.choice._select(mini(1, s.choice.rects.size() - 1))
		await _frames(2)
		_shot(c[0] + "-crossing-go")
		s.queue_free()
		await _frames(2)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
