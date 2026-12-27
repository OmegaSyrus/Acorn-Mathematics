# Test battery

One command runs every automated check of the game:

    python3 -I tools/battery/run_battery.py            # everything (about 25 min on 4 cores)
    python3 -I tools/battery/run_battery.py --suite quick   # unit + art + screens + Level 1 play
    python3 -I tools/battery/run_battery.py --suite play --levels 3 --modes mixed

The optional [rendering benchmark](mobile-performance.md) runs separately
with `--suite profile`. It requires a display and a graphics driver.

It writes `tools/battery/out/summary.md` (pass/fail per run, every FAIL,
script error and warning) and a log per run in `tools/battery/out/logs/`.
CI (`.github/workflows/tests.yml`) runs the same battery on every pull
request and push to main, split into parallel jobs, and uploads the out
folder as build artifacts.

## Release checks on hardware

Runs that include `--suite checks` (including `quick` and `all`) append the
[phone and tablet checklist](device-audio-checks.md) to `summary.md`.
Keep a completed copy with the candidate's release record. The battery
reports automated results only. Speaker clarity, actual device suspension
and update compatibility remain pending until tested on hardware.

## What it covers

| Suite | What runs | Catches |
|---|---|---|
| unit | `tests/run_tests.gd` (every `tests/**/test_*.gd`), the Python reference vectors, the family data contract, the Steam Deck installer | logic, ramps, fight bots, Level path, Ellwynn cues, profiles, family sync, shop and save rules |
| unit (battery) | `tests/battery/test_battery_shop_save.gd` | every shop item drawn (hero art, half-size art, all six die faces), bought one short / exactly / twice, equipped, kept through save and load; a full-play save round trip; 50+ broken or half-written save texts; a save or roster caught mid-write (closed between temp file and rename) |
| art | `tools/battery/art_check.py` | every PNG under art/: saved upscaled (off the pixel grid), half-transparent soft edges, 1-2 pixel dust islands, a sprite with a lost transparent background, backgrounds off the 480x270 2x grid, and every `res://art` / `res://audio` path in code pointing at a real file |
| checks | combat smoke tests, screen checks, voice probes and the production recording manifest | Touch events, mobile frame limits and redraws, menu, Level drop-down, leave confirm, profiles, first turn, Debug jumps, boss flow, Level 2 dice, resume, rewards, book, dice effects and Ellwynn answer lines; the whole game at a Steam Deck's size with a gamepad only, and with taps as Steam sends them (needs xdotool). |
| play | `tools/battery/playthrough.tscn` | all five worlds at all ten Levels, from the menu's Play through the world map, the crossing, its monster fights and mid-crossing miniboss, the door, the boss and back to the map; in three modes (all right; one answer in five wrong; lose before and after the checkpoint and retry both duels) |

The playthrough checks on every question that the choices are different and
hold the answer, that hearts and gems never go negative, that a restart returns
to the flag after the miniboss or to the first stone before it, that the boss pays its world's bucket and the world
is marked beaten at that Level in memory and on disk, that "Try again" shows
after a lost miniboss or boss, that nothing stalls, and that no engine or
script error is printed anywhere (`tools/battery/error_catcher.gd`). It plays
at 30x game speed and answers through the choice widgets, so a world takes
about a minute of wall time.

### Audio regression checks

The checks suite verifies the approved recording hashes and exercises the
real fight entrance for every roster entry at normal speed. A missing,
duplicated, cut-off or overlapping call fails the probe. The combat scenes
test the monster book's three reactions, weapon sounds, ambience transitions
and Ellwynn's two frequency cuts and recovery. The answer and pip probes
exercise counting and wrong answers. The unit suite checks the world
playlists and loads the shipped sounds.

## Art baseline

`tools/battery/art_baseline.json` records today's numbers for every art file,
so existing art is a to-do list, not a red build. A new file must be clean; a
changed file may not get worse. The full table, worst first, is
`tools/battery/out/art-report.md` (`--report <file>`). After cleaning art,
accept the new numbers with `python3 -I tools/battery/art_check.py --update`.

Found on 21 Dec 2026: the eight dice effect strips in `art/dice/fx/` are saved
2x upscaled with 1,800 to 10,000 soft-edged pixels each; the Bog wispling and
four Scrapbook portraits have stray dust pixels; `art/book/` pages are not on
one canvas size.

## Windows and headless runs

Set `GODOT` to the Godot console executable and run the same Python runner.
Each Windows job uses separate APPDATA and LOCALAPPDATA directories.
Headless jobs exercise touch and game state and skip screenshot capture.
Use Linux with Xvfb for screenshots. The weapon smoke test covers buying,
equipping, special attacks, paired foes and staff charges between fights.

For new Level crossings the final roll draws from achievable distances
of at least two where possible. Previously saved crossings keep their
original stone layout and can still end with a single stone.

## Adding a check

- Logic: a `func test_*() -> bool` in any `tests/**/test_*.gd`.
- A screen: a scene that prints `FAIL ...` lines and quits with exit code 1
  on failure; add its path to `CHECK_SCENES` in `run_battery.py`.
- Gotchas: choices ignore presses for 300 ms of real time after they appear,
  so wait real time (`create_timer(0.45, true, false, true)`) before a touch;
  Ellwynn's lines run on real-time timers; the in-game menu resets
  `Engine.time_scale` to 1 when it closes; each Godot run needs its own
  `XDG_DATA_HOME`, seeded with a named child (`"fresh": false`) unless the
  check wants the first-run screens.
