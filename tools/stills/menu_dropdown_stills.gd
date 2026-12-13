## Stills of the main menu after the 2026-12-13 update (Terrence): the
## Level drop-down shut and open (3 and 6 Levels), Shop with no gem count,
## the Scrapbook button, no star marks under the Level box.
##   godot --headless --path . --import
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/stills/menu_dropdown_stills.tscn -- --out=/tmp/shots
extends Node2D

const SaveData := preload("res://logic/core/save_data.gd")
const MapScreen := preload("res://game/map_screen.gd")
const Modes := preload("res://logic/modes/modes.gd")
const InputSetup := preload("res://game/input_setup.gd")

var out_dir := "/tmp"
var stage: Node2D


func _ready() -> void:
	InputSetup.register()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	stage = Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	Ellwynn.offset = stage.position
	await _menu(1, false, "menu-one-level")
	await _menu(3, false, "menu-three-levels")
	await _menu(3, true, "menu-list-open-3")
	await _menu(6, true, "menu-list-open-6")
	Ellwynn.menu_leave()
	get_tree().quit()


func _menu(levels: int, open: bool, name: String) -> void:
	var s := SaveData.new_profile("stills")
	s["ellwynn_intro_seen"] = true
	s["gems"] = 19
	s["difficulty"] = 2 if levels > 1 else 1
	var m := MapScreen.new()
	var shown := {}
	for n in range(1, levels + 1):
		shown[n] = {"id": n, "name": str(n), "available": true}
	m.setup(s, shown, "lava_scroll")
	m.player = {"nickname": "grif", "picture": "fox"}
	stage.add_child(m)
	Ellwynn.menu_enter(s)
	await _frames(4)
	if open:
		m._pick_level()
	await _frames(10)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	m.queue_free()
	await _frames(2)


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame
