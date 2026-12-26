## PC launcher helpers (MAXX on tester1). How a launcher asks the game to
## close cleanly, and full screen without a window manager.
##
## How a launcher asks the game to close cleanly. Godot does not catch
## SIGTERM, so the start script (tools/desktop/acorn-math) catches it, makes
## an empty file and gives the game a few seconds: main.gd looks for that file
## four times a second, saves and quits with code 0.
##   acorn-math.x86_64 --fullscreen -- --fullscreen --quit-file=/run/user/1000/acorn-math-123.quit
extends RefCounted


static func file_from_args(args: PackedStringArray) -> String:
	for a in args:
		if a.begins_with("--quit-file="):
			return a.substr(12)
	return ""


## --fullscreen asks the window manager to fill the screen; a bare X session
## (a kiosk, or a test under Xvfb) has none, and the window would stay
## 1280x720 in the middle. So the window also takes the screen's size and
## corner itself. Under a window manager this changes nothing.
static func fill_screen_if_fullscreen() -> void:
	if not OS.has_feature("pc"):
		return
	# Godot keeps its own --fullscreen to itself, so the start script passes
	# --fullscreen on as a game argument too
	var args := OS.get_cmdline_user_args()
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if not full and not "--fullscreen" in args:
		return
	if not full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var screen := DisplayServer.window_get_current_screen()
	var size := DisplayServer.screen_get_size(screen)
	if DisplayServer.window_get_size() != size:
		# no window manager took the request: a borderless window as big as
		# the screen, at its corner, looks the same
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
		DisplayServer.window_set_size(size)
