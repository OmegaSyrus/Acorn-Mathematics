## godot --headless --path . res://tools/book_check/book_check.tscn
## Both profiles are in memory only.
extends Node

const Screen := preload("res://game/book_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")
const SaveData := preload("res://logic/core/save_data.gd")


func _ready() -> void:
	InputSetup.register()
	var profile := SaveData.new_profile("book test")
	var locked := Screen.new()
	locked.setup(profile)
	add_child(locked)
	assert(locked.choice.rects.size() == 1 + locked.worlds.size())
	for w in locked.worlds:
		var wid := String(w["id"])
		for id in locked.pages[wid]:
			Screen.Book.record(profile, id, 1)
		SaveData.add_mark(profile, wid, Screen.Content.level_id(wid, 1))
	locked.queue_free()
	var before := profile.duplicate(true)
	var screen := Screen.new()
	screen.setup(profile)
	add_child(screen)
	await get_tree().create_timer(0.32).timeout
	var first := 1 + screen.worlds.size()
	var portraits := 0
	for i in screen.worlds.size():
		_tap(screen, i + 1)
		assert(screen.page == i and not screen.reaction.active())
		var wid := String(screen.worlds[i]["id"])
		var ids: Array = screen.pages[wid].duplicate()
		ids.append(wid)
		assert(screen.choice.rects.size() == first + ids.size())
		for k in ids.size():
			for tap in range(1, 5):
				_tap(screen, first + k)
				assert(screen.reaction.id == ids[k] and screen.reaction.taps == (tap - 1) % 3 + 1)
				assert(screen.reaction.active())
				screen.reaction.advance(0.2 if tap != 3 else 0.45)
				await get_tree().process_frame
				screen.reaction.advance(1.0)
				assert(not screen.reaction.active())
			portraits += 1
	assert(profile == before)
	_tap(screen, 0)
	assert(not screen.choice.active)
	screen.queue_free()
	# Let even the pitched-down Space warble release its audio stream.
	await get_tree().create_timer(2.5).timeout
	print("Book reactions passed for ", portraits, " portraits.")
	get_tree().quit()


func _tap(screen: Screen, index: int) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = true
	var rect: Rect2 = screen.choice.rects[index]
	event.position = screen.choice.get_global_transform_with_canvas() * rect.get_center()
	screen.choice.gate.present(Time.get_ticks_msec() - 301)
	screen.choice._unhandled_input(event)
