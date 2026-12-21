## godot --headless --path . res://tools/dice_check/dice_check.tscn
## Shop, purchase, save round trip, actual rolls. No profile is written.
extends Node2D

const DieView := preload("res://game/ui/die_view.gd")
const DiceEffects := preload("res://game/ui/dice_effects.gd")
const StoreScreen := preload("res://game/store_screen.gd")
const Store := preload("res://logic/core/store.gd")
const SaveData := preload("res://logic/core/save_data.gd")

var failed := false


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)


func _ready() -> void:
	preload("res://game/input_setup.gd").register()
	var save := SaveData.new_profile("dice_check")
	save["currencies"] = {"brooches": 85, "feathers": 125, "crystals": 125}
	var shop := StoreScreen.new()
	shop.persist = false
	shop.setup(save)
	add_child(shop)
	shop.tab = "dice"
	shop._present({"what": "tab", "id": "dice"})
	for id in ["lava", "galaxy", "electric", "void", "diamond", "bismuth"]:
		# twelve cards a page (2026-12-21): open the page that holds it
		shop._page_to(id)
		shop._present({"what": "tab", "id": "dice"})
		_check(shop.targets.any(func(t): return t.id == id and t.what == "card"), "Missing card " + id)
		shop._tap_card(id)
		_check(shop.selected == id and not save.owned.has(id), "First tap must only select " + id)
		shop._tap_card(id)
		var restored := SaveData.from_text(SaveData.to_text(save), "dice_check")
		_check(Store.equipped(Store.catalog(), restored, "dice") == id, "Equip and reload " + id)
		await get_tree().create_timer(0.25).timeout
	shop.queue_free()
	var dice := []
	for id in DiceEffects.THEMES:
		var die := DieView.new()
		die.skin = id
		die.position = Vector2(160 + 140 * (dice.size() % 4), 165 + 210 * (dice.size() / 4))
		add_child(die)
		dice.append(die)
		die.roll_to(6, 0.12 * (dice.size() - 1))
	# the last die starts 0.12 s per die later, then tumbles, turns and accents
	await get_tree().create_timer(2.2 + 0.12 * dice.size()).timeout
	for die in dice:
		_check(die.face_on and die.pip_points().size() == 6, "Roll " + die.skin)
		_check(die._accent_t == 1.0 and is_equal_approx(die.self_modulate.a, 1.0), "Restore " + die.skin)
		die.slip = true
		_check(die._theme == "", "Red remains plain " + die.skin)
		die.queue_free()
	await get_tree().process_frame
	print("Dice effects check ", "FAILED" if failed else "passed")
	get_tree().quit(1 if failed else 0)
