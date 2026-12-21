## Stills of the crossing's waiting dice tray (the "Roll" badge over the
## dice) with each dice skin, and the store's dice tab.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1340x800 \
##       res://tools/roll_badge/roll_badge_stills.tscn -- --out=/tmp/shots [--skins=a,b]
extends Node2D

const Content := preload("res://logic/core/content.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")
const Look := preload("res://game/ui/look.gd")
const Store := preload("res://logic/core/store.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const StoreScreen := preload("res://game/store_screen.gd")

var out_dir := "/tmp"
var skins: Array = []


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		if arg.begins_with("--skins="):
			skins = Array(arg.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	if skins.is_empty():
		for it in Store.catalog()["items"]:
			if it["kind"] == "dice":
				skins.append(it["id"])
	var stage := Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	# the store: every page of both tabs, rich enough to buy anything
	var save := SaveData.new_profile("stills")
	save["gems"] = 60
	save["currencies"] = {"crystals": 60, "brooches": 25, "leaves": 60, "feathers": 10}
	Look.apply(save)
	for t in ["hero", "dice"]:
		var st := StoreScreen.new()
		st.persist = false
		st.setup(save)
		stage.add_child(st)
		st.tab = t
		for pg in 3:
			if pg >= st.pages():
				break
			st.page = pg
			st._present({"what": "tab", "id": t})
			await _frames(20)
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("store-%s-%d.png" % [t, pg]))
		st.queue_free()
		await _frames(2)
	var area := Content.area("lava_scroll")
	for id in skins:
		Look.dice_id = id
		var run := ScrollRun.new(area, Content.grades()[1], 3)
		var s := ScrollScreen.new()
		s.setup(run, {"gems": 6}, false)
		stage.add_child(s)
		await _frames(30)
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("tray-%s.png" % id))
		s.queue_free()
		await _frames(2)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
