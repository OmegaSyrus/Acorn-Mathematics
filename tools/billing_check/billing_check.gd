## Exercise the real menus with a local store. Optional -- --shots=<directory>.
extends Node2D

const MainScene := preload("res://scenes/main.tscn")
const SaveStore := preload("res://game/save_store.gd")
const ProfileStore := preload("res://game/profile_store.gd")
const Profiles := preload("res://logic/core/profiles.gd")
const Content := preload("res://logic/core/content.gd")
const Flow := preload("res://logic/path/area_flow.gd")
const Pin := preload("res://game/pin_screen.gd")
const Parents := preload("res://game/grownups_screen.gd")
const FullGame := preload("res://game/billing/full_game_screen.gd")
const Menu := preload("res://game/map_screen.gd")
const TestStore := preload("res://tools/billing_check/test_store.gd")
const Finish := preload("res://tools/battery/finish.gd")

var main
var store := TestStore.new()
var shots := ""
var fails := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	SaveStore.dir = "user://billing-check/"
	DirAccess.make_dir_recursive_absolute(SaveStore.dir)
	var roster := Profiles.new_roster(int(Time.get_unix_time_from_system()))
	Profiles.set_pin(roster, "2468")
	SaveStore.write_to(ProfileStore.path(), Profiles.to_text(roster))
	main = MainScene.instantiate()
	main.access.bind_store(store, "Test store")
	add_child(main)
	await _frames()
	_check(main.screen is Menu and main.screen.available == [1], "only Level 1 on the menu")
	main._boss_win = "first"
	main._start_stage(Content.area("lava_scroll"), 1, Flow.MAP)
	await _frames()
	_check(main.screen._hero_at() == 0 and main.screen.fresh_unlock == -1, "no paid unlock on the map")
	_check(main.screen._open(0) and not main.screen._open(1), "can replay Lava but not play Crystal")
	await _shot("map")
	main.area_id = "crystal_scroll"
	main._enter_area()
	await _frames()
	_check(not main.screen._open(1) and main.save.run == null, "area entry independently guarded")
	main.show_map()
	await _frames()
	await _tap(Menu.GATE_RECT)
	_check(main.screen is Pin, "PIN before Grown-ups")
	for digit in "1111":
		main.screen._key(digit)
	_check(main.screen is Pin and store.purchases == 0, "wrong PIN cannot reach a purchase")
	for digit in "2468":
		main.screen._key(digit)
	await _frames()
	_check(main.screen is Parents and main.screen.state_of(1) == "Full game", "parent sees access limit")
	_check(Parents.level_rect(2) not in main.screen.choice.rects, "no level override while free")
	await _shot("grown-ups")
	await _tap(Parents.GAME_RECT)
	_check(main.screen is FullGame and main.access.can_buy(), "offer in Grown-ups")
	await _shot("purchase")
	await _tap(FullGame.BUY)
	_check(store.purchases == 1 and not main.access.full, "checkout alone grants nothing")
	store.store_updated.emit("cancelled", store.price)
	_check(FullGame.BUY in main.screen.choice.rects and not main.access.full, "can retry after cancellation")
	await _tap(FullGame.RESTORE)
	_check(main.access.can_buy() and not main.access.full, "restore after cancellation finds nothing")
	await _tap(FullGame.BUY)
	store.pending = true
	store.refresh()
	_check(FullGame.BUY not in main.screen.choice.rects, "pending order disables checkout")
	await _shot("pending")
	store.entitled = true
	store.pending = false
	await _tap(FullGame.RESTORE)
	_check(main.access.full and store.purchases == 2, "restore succeeds without another checkout")
	await _shot("restored")
	await _tap(FullGame.BACK)
	_check(main.screen.state_of(1) == "Next" and main.screen.state_of(2) == "Locked", "earned progress retained")
	await _tap(Parents.BACK_RECT)
	main._on_play(1, false)
	await _frames()
	_check(main.screen._open(1) and not main.screen._open(2), "normal progression after restore")
	store.entitled = false
	store.refresh()
	await _frames()
	_check(not main.screen._open(1) and main.screen._open(0), "revocation while map open")
	print("Billing check: ", "PASS" if fails == 0 else "FAIL")
	await Finish.quit(get_tree(), 1 if fails else 0)


func _tap(rect: Rect2) -> void:
	await get_tree().create_timer(0.38).timeout
	var pos: Vector2 = main.screen.get_global_transform_with_canvas() * rect.get_center()
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = pos
		get_viewport().push_input(event, true)
		await _frames()


func _frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _shot(label: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join(label + ".png"))


func _check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		fails += 1
