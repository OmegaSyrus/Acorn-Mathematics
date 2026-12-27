## PC launcher helpers (MAXX on tester1). How a launcher asks the game to
## close cleanly, and full screen without a window manager.
##
## How a launcher asks the game to close cleanly. Godot does not catch
## SIGTERM, so the start script (tools/desktop/acorn-math) catches it, makes
## an empty file and gives the game a few seconds: main.gd looks for that file
## four times a second, saves and quits with code 0.
##   acorn-math.x86_64 --fullscreen -- --fullscreen --quit-file=/run/user/1000/acorn-math-123.quit
extends RefCounted

const SteamDeck := preload("res://game/steam_deck.gd")


static func file_from_args(args: PackedStringArray) -> String:
	for a in args:
		if a.begins_with("--quit-file="):
			return a.substr(12)
	return ""


## Fills the screen: with --fullscreen, and by itself on a Steam Deck or in
## Steam's full screen interface (game/steam_deck.gd). It asks the window
## manager first. A bare X session (a kiosk, or a test under Xvfb) has none,
## and the window would stay 1280x720 in the middle; when nothing has answered
## after WM_WAIT_MS the window takes the screen's size and corner itself.
const WM_WAIT_MS := 1500
## Loading makes the first frames long: this many must pass too.
const WM_WAIT_FRAMES := 30


static func fill_screen(tree: SceneTree) -> void:
	if not OS.has_feature("pc") or DisplayServer.get_name() == "headless":
		return
	# Godot keeps its own --fullscreen to itself, so the start script passes
	# --fullscreen on as a game argument too
	var full := _is_full()
	if not full and not "--fullscreen" in OS.get_cmdline_user_args() and not SteamDeck.wants_full_screen():
		return
	if not full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# a window manager resizes the window a moment later, not at once
	var until := Time.get_ticks_msec() + WM_WAIT_MS
	var frames := 0
	while Time.get_ticks_msec() < until or frames < WM_WAIT_FRAMES:
		if _fills():
			return
		await tree.process_frame
		frames += 1
	var screen := DisplayServer.window_get_current_screen()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
	DisplayServer.window_set_size(DisplayServer.screen_get_size(screen))


static func _fills() -> bool:
	return DisplayServer.window_get_size() == DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


static func _is_full() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
