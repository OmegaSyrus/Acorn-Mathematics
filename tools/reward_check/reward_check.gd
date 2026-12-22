## In-memory test. No player files, profile sync or gameplay rolls.
## godot --headless --path . res://tools/reward_check/reward_check.tscn
extends Node2D

const Finish := preload("res://tools/battery/finish.gd")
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
	for level in range(1, Content.LEVEL_COUNT + 1):
		for w in Content.worlds():
			SaveData.add_mark(profile, w.id, Content.level_id(w.id, level))
			if level == 1:
				assert(Flair.rank_for(Look.hero_marks) == (2 if w.id == "space" else 1))
		var heroes := Store.grant_level_rewards(Store.catalog(), profile, Content.worlds())
		if level <= 6:
			assert(heroes.size() == 2)
			assert(profile["topper"] == heroes[1])
		else:
			assert(heroes.is_empty())
		assert(Flair.rank_for(Look.hero_marks) == [2, 2, 3, 3, 3, 4][mini(level, 6) - 1])
		var before := profile.duplicate(true)
		var screen := WorldMap.new()
		screen.setup(profile, Content.worlds(), -1, mini(level + 1, Content.LEVEL_COUNT), heroes)
		screen.lines = Ellwynn.after_boss_lines("pass", true, false, level)
		add_child(screen)
		await get_tree().create_timer(1.1).timeout
		assert(screen._reward_level == level)
		if level <= 6:
			assert(screen._pop_hero == heroes[0] and screen._pop_topper == heroes[1])
			assert(Look.topper_id == heroes[1])
		else:
			assert(screen._pop_hero == Look.hero_id and screen._reward_name == "")
		assert(screen._pop >= 0.99 and screen.choice.active)
		if "--snap" in OS.get_cmdline_user_args() and level == Content.LEVEL_COUNT:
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
	menu.setup(profile, {10: {"name": "10", "available": true}}, "lava_scroll")
	add_child(menu)
	await get_tree().process_frame
	assert(menu.grade_id == 10)
	menu.queue_free()
	await get_tree().process_frame
	Look.apply(SaveData.new_profile("other"))
	assert(Flair.rank_for(Look.hero_marks) == 0)
	print("PASS 10 Level reveals, 4 cosmetic ranks, golden enemies, hero secret and profile isolation")
	await Finish.quit(get_tree(), 0)
