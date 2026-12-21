## In-memory test. No player files, profile sync or gameplay rolls.
## godot --headless --path . res://tools/reward_check/reward_check.tscn
extends Node2D

const WorldMap := preload("res://game/world_map_screen.gd")
const Menu := preload("res://game/map_screen.gd")
const InputSetup := preload("res://game/input_setup.gd")
const Content := preload("res://logic/core/content.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const Store := preload("res://logic/core/store.gd")
const Look := preload("res://game/ui/look.gd")
const Flair := preload("res://game/ui/hero_flair.gd")
const Golden := preload("res://game/ui/golden_monster.gd")
const ThemeArt := preload("res://game/ui/world_theme.gd")
const Scroll := preload("res://game/scroll_screen.gd")


func _ready() -> void:
	InputSetup.register()
	position = ((get_viewport_rect().size - Vector2(960, 540)) * 0.5).round()
	var profile := SaveData.new_profile("preview")
	Look.apply(profile)
	var rare := 0
	for i in 1024:
		if Golden.appears(i, 1, 12):
			rare += 1
	assert(rare > 0 and rare < 100)
	var src := ThemeArt.monster_texture("blorp")
	var gold := Golden.portrait(src)
	assert(gold != src and gold.get_size() == src.get_size() and Golden.portrait(src) == gold)
	var crossing := Scroll.new()
	crossing.free()
	assert(Flair.rank_for(Look.hero_marks) == 0)
	for level in range(1, 7):
		for w in Content.worlds():
			SaveData.add_mark(profile, w.id, Content.level_id(w.id, level))
			if level == 1:
				assert(Flair.rank_for(Look.hero_marks) == (2 if w.id == "space" else 1))
		var heroes := Store.grant_level_rewards(Store.catalog(), profile, Content.worlds())
		assert(heroes.size() == 2)  # the Level's hero and its topper
		assert(profile["topper"] == heroes[1])
		assert(Flair.rank_for(Look.hero_marks) == [2, 2, 3, 3, 3, 4][level - 1])
		var before := profile.duplicate(true)
		var screen := WorldMap.new()
		screen.setup(profile, Content.worlds(), -1, mini(level + 1, 6), heroes)
		add_child(screen)
		await get_tree().create_timer(1.1).timeout
		assert(screen._pop_hero == heroes[0] and screen._pop_topper == heroes[1] and screen._reward_level == level)
		assert(Look.topper_id == heroes[1])
		assert(screen._pop >= 0.99 and screen.choice.active)
		if "--snap" in OS.get_cmdline_user_args() and level == 6:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://.godot/reward-preview.png")
		screen.choice._pick(0)
		await get_tree().process_frame
		assert(screen._pop_hero == "" and screen.choice.rects.size() == 5)
		for pat in 3:
			screen._pat_hero()
		assert(screen._sneeze_at == screen._t)
		await get_tree().process_frame
		assert(profile == before)
		screen.queue_free()
		await get_tree().process_frame
	var menu := Menu.new()
	menu.setup(profile, {6: {"name": "6", "available": true}}, "lava_scroll")
	add_child(menu)
	await get_tree().process_frame
	assert(menu.grade_id == 6)
	menu.queue_free()
	await get_tree().process_frame
	Look.apply(SaveData.new_profile("other"))
	assert(Flair.rank_for(Look.hero_marks) == 0)
	for player in Beeper.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	await get_tree().create_timer(0.6).timeout
	print("PASS 6 Level reveals, 4 cosmetic ranks, golden enemies, hero secret and profile isolation")
	get_tree().quit()
