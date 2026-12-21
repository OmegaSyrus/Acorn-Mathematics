## Stills of the world select screen (2026-12-21 revamp: miniature island
## previews, no yellow highlights). Its own save in memory; nothing written.
##   godot --headless --path . --import
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/stills/world_select_stills.tscn -- --out=/tmp/shots
extends Node2D

const Content := preload("res://logic/core/content.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")

var out_dir := "/tmp"
var stage: Node2D


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	stage = Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	var worlds := Content.worlds()

	var fresh := SaveData.new_profile("stills")
	await _map(fresh, worlds, -1, 1, "world-select-0-fresh", 12)

	var mid := SaveData.new_profile("stills")
	for wid in ["lava_caves", "crystal_mines"]:
		SaveData.add_mark(mid, wid, Content.level_id(wid, 1))
	await _map(mid, worlds, -1, 1, "world-select-1-two-beaten", 12)
	# the Bog's lock coming off, part way and done
	await _map(mid, worlds, 2, 1, "world-select-2-unlock-pop", 62)

	var all := SaveData.new_profile("stills")
	for w in worlds:
		SaveData.add_mark(all, w["id"], Content.level_id(w["id"], 1))
	await _map(all, worlds, -1, 1, "world-select-3-all-beaten", 12)
	get_tree().quit()


func _map(save: Dictionary, worlds: Array, unlock: int, level: int, name: String, frames: int) -> void:
	var w := WorldMapScreen.new()
	w.setup(save, worlds, unlock, level)
	stage.add_child(w)
	await _frames(frames)
	_shot(name)
	w.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
