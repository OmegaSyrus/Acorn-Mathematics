# Steam Deck

The Linux build is a native Steam Deck game: no Proton, the whole game on the
Deck's buttons, on its touch screen, or both, at 1280x800. The controller
itself is described in [desktop.md](desktop.md); this page is what is special
to the Deck.

Installed and played on a real Deck on 2026-12-27 (Steam Deck OLED, SteamOS
3.9.8, Game Mode): the installer added the Steam shortcut and its pictures,
the game found the built-in controller and drew with OpenGL 3, and Lava Caves
was played to the first miniboss. The rest of the checks below ran on a PC
Linux at 1280x800 with a made-up gamepad, real X clicks and a made-up Steam.

## Installing (Desktop Mode, once)

1. Copy `acorn-math-steam-deck.tar.gz` to the Deck and extract it.
2. Double-click `install-acorn-math.sh`, choose Execute.
3. Back in Game Mode: Library, Non-Steam, Acorn Math.

`tools/desktop/steam-deck/install-acorn-math.sh` copies the game to
`~/Games/acorn-math`, adds it to the application menu, asks Steam to add it
(`steamos-add-to-steam`, SteamOS's own tool) and, once Steam has given the
shortcut its number, puts the library pictures in Steam's grid folder
(`add_to_steam.py`; it only reads `shortcuts.vdf`). Running a newer package
updates the game. Saves are in `~/.local/share/acorn-math` and stay.
The pictures are made from the game's art by `tools/desktop/make_steam_art.py`.

## What the game does on a Deck

`game/steam_deck.gd` knows a Deck by `SteamDeck=1`, which Steam sets, or by
the machine's name (Valve Jupiter or Galileo).

- **Full screen by itself** on a Deck and in Steam's full screen interface.
- **1280x800** shows 864x540 of the 960x540 design (x 48 to 912). Every
  button is inside that; the main menu's Quit moved in for it.
- **Letters for names** (`game/ui/name_keys.gd`): typing a player's name needs
  no keyboard, for a finger or the controller. A real keyboard still works.
- **Touch**: Steam hands a finger to a game as a mouse that jumps to the spot
  and clicks at once. The game takes that as a tap, and keeps the mouse
  pointer hidden unless a mouse or trackpad really moves.
- **Close from Steam** saves first, through the `acorn-math` start file.
- The grown-up screens say "Steam Deck" (or "computer") where they said
  "tablet".

## What Valve checks for "Verified"

From the [Deck compatibility review](https://partner.steamgames.com/doc/steamdeck/compat):

| Asked | Here |
| --- | --- |
| The default controller layout reaches everything | yes, `tools/deck_check` searches every screen |
| Button pictures match the controller | the hand shows a round A until the child knows it |
| Typing works without a keyboard | the game's own letters |
| 1280x800, readable (9 px letters at least) | yes, the smallest is about 21 px |
| No launcher, no warnings | none |
| 30 frames a second | not measured on a Deck |

## Still to try on a real Deck

- Buttons and sticks in Game Mode. If they do nothing, the game's controller
  settings in Steam should be on the **Gamepad** layout.
- A tap, a hold (Reset's Yes) and a drag along the crossing with a finger.
- Sleep in the middle of a crossing, and wake.
- Battery use, and the frame rate at Native.
- `~/.local/share/acorn-math/pads.log` lists what the game saw of the
  controls, if they misbehave.

## Later, with a Steam page

With an app id of its own the game no longer needs the installer. Set in
Steamworks: the Gamepad template as the default layout, Touch API Pass-through
(real touch instead of the mouse), and Auto-Cloud on
`~/.local/share/acorn-math` for the saves, without `logs/` and `shader_cache/`.

## Checking

```
godot --headless --path . res://tools/deck_check/deck_check.tscn -- --mobile-pacing
python3 -I tools/desktop/steam-deck/test_install.py
```

`deck_check` (in the battery) makes a player, visits every screen and beats
Lava Caves with a gamepad only; with `--part=touch` it does it with X clicks.
`tools/desktop/build_desktop.sh` makes `build/acorn-math-steam-deck.tar.gz`,
a test build: the finished game with the Debug menu kept on (Debug on the main
menu, the View button in a crossing or a fight). `--store` makes it without,
for selling. The switch is the `test_tools` feature of the "Steam Deck test"
export preset (`BuildInfo.test_tools()`); the tablet, Linux and Windows
presets don't have it.
