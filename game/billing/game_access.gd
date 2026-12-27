## One installation-wide license. No purchase state in child profiles or family backups.
## Only store builds opt in. Editor and private sideload QA keep the full test curriculum.
extends RefCounted

signal changed

const Content := preload("res://logic/core/content.gd")
var store: Object
var managed := false
var full := true
var state := "owned"
var price := ""
var store_name := ""


func start() -> void:
	if Engine.has_singleton("AcornPlay") or OS.has_feature("acorn_play"):
		var play := Engine.get_singleton("AcornPlay") if Engine.has_singleton("AcornPlay") else null
		bind_store(play, "Google Play")


## A provider reports verified ownership separately from UI status. A pending
## purchase, a displayed price and a successful launch never grant access.
func bind_store(provider: Object, name: String) -> void:
	managed = true
	store_name = name
	store = provider
	full = false
	state = "unavailable"
	if store == null:
		return
	store.connect("store_updated", _on_update)
	full = store.owns()
	restore()


func _on_update(status: String, localized_price: String) -> void:
	full = store.owns()
	state = status
	price = localized_price if status in ["available", "cancelled"] and not full else ""
	changed.emit()


func busy() -> bool:
	return state in ["checking", "checkout", "verifying", "confirming"]


func restore() -> void:
	if store == null or busy():
		return
	state = "checking"
	price = ""
	changed.emit()
	store.refresh()


func can_buy() -> bool:
	return managed and not full and state in ["available", "cancelled"] and not price.is_empty()


func buy() -> void:
	if not can_buy():
		return
	var displayed := price
	state = "checkout"
	price = ""
	changed.emit()
	store.purchase(displayed)


func allows(area: String, grade: int) -> bool:
	return full or (area == "lava_scroll" and grade == Content.level_id("lava_caves", 1))


func allows_world(world: Dictionary, level: int) -> bool:
	return full or (level == 1 and world.get("id") == "lava_caves" and world.get("area") == "lava_scroll")
