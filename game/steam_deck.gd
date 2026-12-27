## Steam Deck and SteamOS (2026-12-27): what the game does by itself there.
## Steam sets SteamDeck=1 for what it starts on a Deck (Game Mode and the
## desktop) and SteamGamepadUI=1 in its full screen interface (Game Mode, Big
## Picture, a Steam Machine on a TV). Started outside Steam, the machine's own
## name tells: a Deck is a Valve "Jupiter" (LCD) or "Galileo" (OLED).
extends RefCounted

const MODELS := ["Jupiter", "Galileo"]
const DMI := "/sys/devices/virtual/dmi/id/"

static var _deck := -1


static func is_deck() -> bool:
	if _deck < 0:
		_deck = int(OS.has_feature("linux") and deck_from(OS.get_environment("SteamDeck"),
				_dmi("board_vendor"), _dmi("product_name")))
	return _deck == 1


## The rule alone, for the tests.
static func deck_from(steam_deck: String, vendor: String, product: String) -> bool:
	return steam_deck == "1" or (vendor == "Valve" and product in MODELS)


## Steam's full screen interface is running the game.
static func in_game_mode() -> bool:
	return OS.has_feature("pc") and (OS.get_environment("SteamGamepadUI") == "1"
			or OS.get_environment("XDG_CURRENT_DESKTOP") == "gamescope")


## Fill the screen without being asked: Game Mode shows nothing else, and a
## Deck's own screen is too small for a window.
static func wants_full_screen() -> bool:
	return is_deck() or in_game_mode()


## What the grown-up screens call the thing the game runs on.
static func device_word() -> String:
	if is_deck():
		return "Steam Deck"
	return "computer" if OS.has_feature("pc") else "tablet"


static func _dmi(name: String) -> String:
	return FileAccess.get_file_as_string(DMI + name).strip_edges() if FileAccess.file_exists(DMI + name) else ""
