# PC builds (Windows and Linux) with a controller

The tablet game also runs on a PC. Touch and the mouse work as before; a
gamepad (Xbox, PlayStation, 8BitDo, GameSir, Luna, anything SDL knows) plays
the whole game with no keyboard or mouse. The Steam Deck package is in
[steam-deck.md](steam-deck.md).

## How the controller plays

`game/pad_cursor.gd` (autoload `PadCursor`) shows a yellow hand once a pad
button is pressed. The hand taps for the child, as one finger on the screen,
so every screen works without its own controller code.

| Pad | Does |
| --- | --- |
| D-pad | jumps the hand to the next button, stone, shield or tile that way |
| Left stick | moves the hand freely (the die, Ellwynn, anything); let go, it settles on the nearest target |
| A | taps where the hand points (hold to hold, e.g. Reset's Yes; move while holding to drag). On a die's dot the hand goes on to the next dot, so A, A, A counts a roll |
| Right stick | drags sideways (scrolls the crossing to far stones) |
| Start (short press) | opens and closes the in-game menu |
| B, Luna's Back key | closes the in-game menu, a list or a question; elsewhere the screen's own Back |
| X | deletes a letter (names), clears the PIN |
| L1, R1 | turn the tabs in the Shop and the Scrapbook |
| Y | Ellwynn says the question again |
| Select, Guide, stick clicks | nothing (left for the launcher's close holds) |

The hand goes by itself to the screen's starting button when a new set of
choices shows, to the Roll box when a roll is wanted, and to Go once a
stone is picked, so a child mostly presses A, the d-pad and A again. It rests
low on a stone or a shield, so the number stays in sight. The first press
only brings the hand out. A round "A" beside it shows until A was pressed six
times, and again after 8 quiet seconds. Touch or the mouse hides the hand.
The d-pad scrolls the crossing when the next stone is past the screen's edge.

Targets come from the screens unchanged: every active choice widget, any
node with `pad_targets()` / `targets()` / a `targets` or `buttons` array of
`{rect}`, and `pad_focus()` for one spot to jump to. `pad_modal()` (an open
menu, list or question) hides every other target. `pad_back_rect()`,
`pad_x_rect()` and `pad_shoulder(step)` name what B, X, L1 and R1 tap;
`pad_reveal(rect)` scrolls a far target into view. A new screen with a Back
button needs `pad_back_rect()`; `tools/deck_check` fails without it.

Keyboard: arrows and Space/Enter still drive the choice widgets, Escape the
menu, F11 full screen.

## PC-only behaviour

- **Quit**: a red Quit button top right of the main menu and a Quit row in
  the in-game menu (`OS.has_feature("pc")`). Saves, exits with code 0.
- **Saves** live in `~/.local/share/acorn-math/` on Linux and
  `%APPDATA%\acorn-math\` on Windows (`config/use_custom_user_dir.pc`). The
  tablet keeps its own app storage.
- **Window title** "Acorn Math".
- **Full screen**: `--fullscreen` fills the screen even with no window
  manager (a borderless window the size of the screen). A Steam Deck and
  Steam's full screen interface need no flag.
- **Names** are typed on the game's own letters (`game/ui/name_keys.gd`), by
  finger, mouse or controller; a real keyboard works too.
- **Clean stop**: Godot does not catch SIGTERM, so the Linux start file
  `acorn-math` starts the game with SIGTERM/SIGINT/SIGHUP ignored (MAXX
  signals the whole process group), catches them itself, makes a file the game watches
  (`--quit-file=`), and the game saves and exits (about 0.5 s; killed after
  4 s if it hangs). The start file stays alive until the game closes and
  returns its exit code.

- **Pads log**: every controller that connects is written to
  `user://pads.log` (name, SDL GUID, known or not, USB ids). A GameSir (USB
  vendor 0x3537) the game does not know gets the Xbox 360 (xpad) layout.

## Building

```
tools/desktop/build_desktop.sh
```

Needs Godot 4.7.2 and its `linux_release.x86_64` and
`windows_release_x86_64.exe` export templates in
`~/.local/share/godot/export_templates/4.7.2.stable/`. Makes:

- `build/acorn-math-linux-x86_64.tar.gz`: one folder `acorn-math/` with
  `acorn-math` (start file), `acorn-math.x86_64`, `acorn-math.pck`,
  `maxx-app.json` and `cover.png` (1104x784, picture in the upper half, no
  title: MAXX crops a 276x196 tile from the middle and writes the name over
  the faded lower half; `tools/desktop/make_cover.py`).
  For MAXX on tester1, unpack into `~/.local/share/maxx/apps/`.
- `build/acorn-math-windows-x86_64.zip`: `AcornMath.exe` with the game data
  inside. Unsigned; MAXX wraps it into a signed `.maxxapp` with its own tool.
- `build/acorn-math-steam-deck.tar.gz`: the Linux game with its installer for
  SteamOS ([steam-deck.md](steam-deck.md)).

## Checking

`godot --headless --path . res://tools/pad_check/pad_check.tscn` plays from a
new install to a picked stone and the in-game menu with a made-up gamepad
only (also in the test battery). `tools/deck_check` covers every screen and a
whole world ([steam-deck.md](steam-deck.md)).
