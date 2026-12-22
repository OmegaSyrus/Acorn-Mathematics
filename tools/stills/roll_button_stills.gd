## Stills of the ROLL badge on its world-frame panel, which stands in for the dice tray
## while the dice wait (Terrence 2026-12-22), one per world.
##   godot --path . res://tools/stills/roll_button_stills.tscn -- --out=/tmp/shots
extends Node2D

const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")

const CASES := [
	["lava", "lava_scroll", 12],
	["crystal", "crystal_scroll", 22],
	["bog", "bog_scroll", 32],
	["mushroom", "mushroom_scroll", 42],
	["space", "space_scroll", 52],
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
		var run := ScrollRun.new(Content.area(c[1]), levels[c[2]], 5 + c[2])
		var s := ScrollScreen.new()
		s.setup(run, {"gems": 6}, false)
		stage.add_child(s)
		await _frames(20)
		_shot(c[0] + "-roll")
		s.queue_free()
		await _frames(2)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
