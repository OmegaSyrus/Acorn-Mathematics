extends "res://tests/support/test_case.gd"

const BuildInfo := preload("res://logic/core/build_info.gd")
const WorldTheme := preload("res://game/ui/world_theme.gd")
const FighterAnim := preload("res://game/fight/fighter_anim.gd")


func test_overlay_shortcuts_follow_the_build() -> bool:
	preload("res://game/input_setup.gd").register()
	eq(InputMap.has_action("debug"), BuildInfo.test_tools(), "debug action")
	if BuildInfo.test_tools():
		eq(InputMap.action_get_events("debug").size(), 2, "keyboard and controller")
	return true


## Only the Deck's test build carries the Debug menu into a finished game: the
## tablet, Linux and Windows presets, which are what a store would get, do not.
func test_debug_menu_only_in_the_test_preset() -> bool:
	var cfg := ConfigFile.new()
	eq(cfg.load("res://export_presets.cfg"), OK, "export presets")
	for section in cfg.get_sections():
		if section.ends_with(".options"):
			continue
		var name := str(cfg.get_value(section, "name"))
		var has := BuildInfo.TEST_TOOLS in str(cfg.get_value(section, "custom_features", "")).split(",")
		eq(has, name == "Steam Deck test", "Debug menu in " + name)
	return true


func test_monsters_face_the_hero_at_both_sizes() -> bool:
	# A new fighter needs a visual check of both the fight and crossing art.
	var mirrored := ["blorp", "craggy", "surtling", "mimic", "lava_miniboss", "wispling",
			"draugr", "boggart", "moon_hobgoblin", "fenrir_pup", "space_miniboss", "wisp_king"]
	var unmirrored := ["knocker", "gem_dwarf", "svartalf", "crystal_miniboss", "nixie",
			"tiddy_mun", "bog_miniboss", "pixie", "hobgoblin", "mushroom_miniboss", "star_squirrel", "wisp_queen"]
	for id in WorldTheme.MONSTER_ART.keys() + ["wisp_king", "wisp_queen"]:
		check(mirrored.has(id) != unmirrored.has(id), "review the facing of " + id)
		var sign := -1.0 if id in mirrored else 1.0
		eq(WorldTheme.face_left_sign(id), sign, id + " in a fight")
		eq(WorldTheme.face_left_sign(id, true), 1.0 if id == "fenrir_pup" else sign, id + " on the small crossing")
	return true


func test_attack_effects_aim_at_the_player_on_contact() -> bool:
	for id in ["wispling", "crystal_miniboss"]:
		var anim := FighterAnim.new(id)
		var mirror := WorldTheme.face_left_sign(id) < 0
		check(anim.play("attack", 0.0) > 0, id + " attack")
		var hit := anim.frame(anim.contact_time("attack") + 0.001)
		eq(anim.mirror_frame(0, mirror), mirror, id + " windup")
		eq(anim.mirror_frame(hit, mirror), id == "crystal_miniboss", id + " strike")
	return true
