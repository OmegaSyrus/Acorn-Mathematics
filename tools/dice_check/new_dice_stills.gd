## Stills of the Electric, Void, Diamond and Bismuth dice (Terrence
## 2026-12-21): each die rolled on a crossing backdrop, caught mid landing
## effect and later with only its always-on look, plus the shop's dice page.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 \
##       res://tools/dice_check/new_dice_stills.tscn -- --out=/tmp/shots
extends Node2D

const DieView := preload("res://game/ui/die_view.gd")
const Store := preload("res://logic/core/store.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const StoreScreen := preload("res://game/store_screen.gd")
const Look := preload("res://game/ui/look.gd")
const IDS := ["electric", "void", "diamond", "bismuth"]

var out_dir := "/tmp"


func _ready() -> void:
	preload("res://game/input_setup.gd").register()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bg := Sprite2D.new()
	bg.texture = load("res://art/crystal/cave-bg.png")
	bg.centered = false
	bg.scale = Vector2(960, 540) / bg.texture.get_size()
	add_child(bg)
	var dice := []
	for i in IDS.size():
		var die := DieView.new()
		die.skin = IDS[i]
		die.position = Vector2(150 + 220 * i, 270)
		add_child(die)
		dice.append(die)
	await get_tree().process_frame
	for die in dice:
		die.roll_to(5)
	# land (tumble 0.95 + settle 0.15 + turn 0.35), then catch the accent
	for k in 4:
		await get_tree().create_timer(1.5 if k == 0 else 0.12).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/new-dice-land-%d.png" % k)
	for k in 3:
		await get_tree().create_timer(0.45).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/new-dice-idle-%d.png" % k)
	for die in dice:
		die.queue_free()
	bg.queue_free()
	var save := SaveData.new_profile("stills")
	save["currencies"] = {"crystals": 200, "brooches": 200, "feathers": 200}
	Look.apply(save)
	var st := StoreScreen.new()
	st.persist = false
	st.setup(save)
	add_child(st)
	st.tab = "dice"
	st._page_to("bismuth")
	st._present({"what": "tab", "id": "dice"})
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/new-dice-shop.png")
	get_tree().quit()
