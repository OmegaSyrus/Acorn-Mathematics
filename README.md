# Acorn Mathematics: Godot graybox (Phase 1, the path)

Prototype only, never shipped (plan 0.18, section 15). Placeholder shapes, no art.
One area, Lava Caves 1: 10 tasks (6 path steps, 2 doors, 2 chests) at Acorn or Sprout,
with the real fail rule.

## The lava crossing (default area)

`lava_scroll` is the first round at Acorn: a run of 9 guesses across rocks in the lava,
left to right. The crossing has as many rocks as the 9 answers add up to (Terrence,
2026-11-07), so each run is drawn first and its length follows; a wrong rock starts a new
run with new answers. Every guess lands on a chest or a monster except the last, which
reaches the far shore. After a wrong guess Ellwynn says the right answer (1 to 6,
`audio/voice/ellwynn/answer-*.mp3`) while the music dips; fights do the same.
Tap the dice tray to roll two dice (add, or subtract with a red die), then tap the rock
that many spaces ahead (always 1 to 5). A right rock resolves its space: a chest gives 1
gem (2 one time in 6), a monster starts a fight. A wrong rock sinks the slime with a blorp and the
crossing starts again. Art is in `art/lava/` (PixelLab, see the project's art folders).
Every hero and enemy sits on one pixel grid: one art pixel is one unit of the 960x540
frame (`Look.CHAR_PX` in `game/ui/look.gd`). Characters are never scaled; a character that
needs another size gets art made at that size.
The old ten-task path is still there: `godot --path . -- --area=lava_1`.

### Through the door (Terrence, 2026-11-07)

The door at the end of the crossing leads on: the Surtling Chief miniboss duel (numerals,
a loss restarts only the duel), then the Skeleton Dragon boss (Match Bounce; a win pours
the gem bucket, a loss offers Try or Map), then the mini map of the five worlds
(`content/worlds.json`, `game/world_map_screen.gd`). Only worlds with an area are open;
the rest show a lock until they are built. Tapping an open world opens its main menu.
An area file names its `miniboss` and `boss`; `logic/path/area_flow.gd` orders the steps
and saves the one in progress as the run (`{"area", "grade", "stage"}`), so closing the
app after the door opens the duel or boss again from the main menu's Go.

## Children, Guest, parent PIN and the family contract (2026-11-16)

Groundwork for logins and cloud saves (ship plan Phase 4, parent app plan v2).
Nothing goes online yet; the game plays exactly as before with no account.

- **Device id.** Each install makes a random id at first launch
  (`user://device.json`, `game/device_id.gd`). It carries a hash of the
  hardware id, so a copy restored onto another tablet makes its own id.
- **Children.** Saves are one file per profile (`user://profile_<id>.json`)
  with random profile ids; the roster is `user://profiles.json`
  (`logic/core/profiles.gd`). The first launch of this build moves the old
  `profile_1.json` into the first profile ("Player 1") and keeps the old file
  as `profile_1.v1.json`.
- **Who is playing?** Shown at launch when two or more children share the
  tablet, and from the player button at the top left of the main menu. Guest
  plays and saves here but will never sync.
- **Grown-ups.** The panel now has Children (add up to six, tap a picture or
  name to change it, hold Remove for 3 s) and Set/Change PIN. With a PIN set,
  holding Grown-ups asks for it; "Forgot PIN?" asks a grown-up sum and clears it.
- **Save version 2** (`acorn.save`): schema, game id and per-device gem
  counts so saves from several tablets merge exactly (`SaveData.merge`).
- **Play log version 2**: game, device, profile, sequence, launch count,
  build and a skill id on every answer.
- **Contract**: `docs/contract/` (schemas, samples, skill list, API,
  retention) and `docs/backend/README.md`. `python3 -I tools/contract/check.py`
  checks the samples; `tests/test_contract.gd` checks what the game writes.
- Stills: `res://tools/stills/family_stills.tscn` (same command as the others).

## Reset

The main menu's small grey Reset button (top right) asks "Reset all?". No keeps
everything; Yes only works when held down for 3 seconds, so a child tapping around
can't wipe the save. It clears gems, purchases, marks, the saved run and Ellwynn's intro.

## The Level path (Phase 1 of the ship plan, 2026-11-16)

Level N is one pass Lava, Crystal, Bog, Mushroom, Space at Level N; beating Space opens
Level N+1 at Lava. The main menu shows "Level: N" (tap to step back to a Level already
reached), the map shows what is open and done at that Level, and only play moves a child
on. The math is one 30-step ladder in `content/levels.json`, one new thing per step, each
crossing opening with 3 warm-up guesses at the step before. Details, the bonus rules and
the full table: `docs/level-path.md`.

## Grown-ups and level marks (Terrence, 2026-11-12)

- The main menu's small grey Grown-ups button (left of Debug) does nothing on a
  tap; held down for 3 seconds (a bar fills after the first second) it opens the
  Grown-ups panel (`game/grownups_screen.gd`). Since Phase 1 (2026-11-16) it has
  no world switches: it shows the child's Level and each world Done, Next or
  Locked at it.
- Every world records a gold mark per level beaten (boss and all,
  `save["marks"]`) and a bright star when that level's crossing was cleared
  without losing a heart (`save["stars"]`, from `ScrollRun.hurt`). The map
  shows six marks under each world (levels 1-3 over 4-6, the menu's level
  framed); the main menu shows each world's mark at the picked level under
  the difficulty (`game/ui/marks.gd`).
- Stills: `res://tools/stills/marks_stills.tscn` (same command as the others).

### Fights, hearts, menu and map (Terrence, 2026-11-07, version 0.15.0)

- The main menu says "Difficulty: Acorn" (tap the difficulty to step through
  the open ones) and its Play goes to the map. Tapping an open world plays it;
  a crossing, duel or boss in progress there picks up again.
- The map unlocks a world once the one before it is beaten (the lock pops off
  the first time). An unlocked world with no area yet says "Soon".
- On the crossing the picked answer goes after the "=": green when right (the
  dragon jumps 4 times), red when wrong.
- A heart stone (step 3, the stone just past Blorp) adds a heart. The hero's
  hearts show under the talk box and carry into and out of each fight, up to
  5; a restart gives back 3 and the heart stone.
- Fights take turns: "Block!" first (the monster attacks; a wrong shield
  costs a hero heart), then "Shield bash!" (a right shield costs the monster a
  heart; a wrong one is a miss, no heart lost). The duel works the same way.
- The Surtling Chief has 5 hearts. Beating it leaves a door with a GO! arrow
  where it stood; tapping the door leads to the boss.
- The boss fight's aim is a dashed line along the ball's real path up to the
  first thing it hits (ghost pegs don't stop it).
- 3 lives on the crossing (Terrence 2026-11-08, 0.15.1): a wrong stone costs a
  heart. The dragon hops onto it, starts to sink, hops back, a heart breaks, and
  the same guess is rolled again with new dice. Losing the last heart sinks it
  and the crossing starts over with 3. The hearts are bottom left, above the
  progress bar, and are the same hearts the fights use.
- Stills: `res://tools/stills/rework_stills.tscn` (same command as the others).

### Top bar and the dragon's shield (Terrence, 2026-11-12, 0.18.2)

- The crossing's talk box is a long thin box above the dice ("Roll") box.
  The hearts are in the upper left, and Ellwynn's answer pop-in sits just
  below them, on the crossing and in fights.
- In fights the dragon holds his shield again: low at his side, raised out
  in front to block a swing and to shield bash.

### The difficulty curve (Terrence, 2026-11-12)

- Fights ask the step before: a monster fight asks the previous level's fight
  along the level path (Lava 1 to 6, Crystal, Bog, Mushroom, Space), so new
  ideas only come on the stones. Lava 1 keeps its own; the duel keeps the level's.
  `Content.levels()` works it out as `monster_fight`. Debug has a **Fights** switch
  (Phase 2 of the ship plan, 2026-11-28): "step before" (the default) or "own math"
  (the level's own fight), kept in the save as `fight_math`; every play log line
  notes it as `fights`.
- Lava 2 to 6 play their first 2 of 7 guesses at the Lava level before's math;
  every Bog level ramps in 3 stages like the Crystal Mines.
- The Bog has a second heart stone (step 7, just past Tiddy Mun).
- Boss: 8 balls everywhere, 8 boss hearts at Acorn and 6 above, so naming right
  wins most fights even with poor aim (`logic/bounce/README.md`).
- `tests/test_clear_chance.gd` prints how often a player who is right 85% of the
  time clears each level's crossing in one try.

## The store

The Shop has tabs for heroes, dice skins, weapons and Level rewards. Prices and
currencies live in `content/store.json` and purchase rules in `logic/core/store.gd`.
Tap an item and then Buy to equip it immediately. Each profile keeps its own choices.

Weapons apply to monsters, Arena fights and miniboss duels. Boss Bounce keeps
its own rules. Each wrong answer costs one player heart unless protected.

| Weapon | Gems | How it works |
| --- | ---: | --- |
| Basic Shield | Free | Alternate blocking and bashing. A missed bash is safe. |
| Acorn Shield | 10 | A successful block earns two bash rolls. A failed block leaves one. |
| Sword | 15 | Every right answer takes one enemy heart. |
| Bow | 20 | Draw and shoot for three damage. A miss on either roll hurts you and resets the draw. |
| Warhammer | 25 | Land a single hit, then a double hit. A miss resets the chain. |
| Frost Wand | 25 | Two hits in a row freeze the foe until your next mistake, which is safe. |
| Magic Staff | 30 | Every third hit restores one missing heart. Charges carry across fights. |
| Boomerang | 20 | Hit for one damage to earn one safe bonus roll for another hit. |

Run `godot --headless --path . res://tests/fight/weapon_smoke.tscn` to exercise
the shop, switching weapons, combat, paired foes and healing across fights.

Ellwynn says the number before any optional cheer. The last six stone and
combat answers set the chance of a cheer on the next correct answer. A
three-and-three split gives 1 in 7, rising to 1 in 4 after six right or six
wrong. Empty slots are neutral. Switching players clears the history. The
separate victory portrait still appears on one in three wins.

Red and Green Bolt are the robot dragon recolored in code (`Look.painted`).
The gold cup tab holds the heroes won by passing each Level for the first time
(`docs/unlocks-and-modes.md`). Equipped heroes and dice appear on the crossing
and in fights (`game/ui/look.gd`). The take-away die stays red in every skin
(`game/ui/dice_skins.gd`). Hero art is in `art/heroes/` and shop stills are in
`res://tools/stills/store_stills.tscn`.

## Run it

Godot 4.4 (standard build, not .NET). Open `project.godot`, press Play.
Window is 1280x720; F11 toggles fullscreen.
Another area file: `godot --path . -- --area=lava_1_fights` (default `lava_scroll`).
A repeatable run: add `--seed=123` after the `--`.

| | Tablet / mouse | Controller | Keyboard |
|---|---|---|---|
| Roll | flick (or tap) the die tray | A | Space / Enter |
| Move highlight | | d-pad or left stick | arrows / WASD |
| Pick | tap the rock, key or button | A | Space / Enter |
| Count dots (Ellwynn says each number on the crossing until two monsters are beaten) | tap each dot on a landed die | | |
| Hear the question again | tap Ellwynn | Y | R |
| Menu (pause, back to the main menu) | tap the button with three bars, top right | | Esc |
| Debug overlay (seed, dice, answer) | hold the top-left corner 1.5 s | Back / Select | F1 |

Music: the main menu loops `audio/music/menu-welcome-to-math-land.mp3`; the Lava Caves
play the five `audio/music/lava-*.mp3` songs in a random order (`game/music.gd`, autoloaded
as `Music`). The songs are Terrence's.

Choices ignore input for 300 ms after they appear, and only a fresh press picks.

## Record a demo video

`tools/demo/` plays the game by itself with real touch events and a finger dot,
and Godot's Movie Maker writes the video (works headless in the cloud with xvfb):

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
    --write-movie crossing.avi --fixed-fps 30 res://tools/demo/demo.tscn -- --demo=crossing --seed=2
... --write-movie bounce.avi ... -- --demo=bounce --seed=11
```

The crossing demo picks a wrong rock on turn 2 and one wrong shield in the first
fight, then goes through the door, the duel (one wrong shield) and the boss to the mini
map; `--demo=door` starts at the door. The bounce demo names one wrong face. `tools/demo/find_seed.gd` lists seeds
whose crossing meets two or more fights. Delete the profile save first for a clean map.

## Tests

```
python3 -I tools/ref/test_ref.py              # reference: 100k fuzz per grade, bots, replay, resume
python3 -I tools/ref/make_vectors.py          # regenerate tests/vectors/*.json
godot --headless --path . --import            # once, builds the class cache
godot --headless --path . --script tests/run_tests.gd   # all Godot tests, incl. tests/fight/
FUZZ_COUNT=20000 godot ...                     # smaller fuzz for quick runs
```

Godot tests: RNG, problem and replay vectors (must match the Python reference exactly),
100k-problem fuzz per grade, 1000-run perfect and random bots per grade (gate 1: perfect
always clears, random under 1 in 100), resume at every task boundary, fall and chest
rules, 300 ms lockout, content checks.

## Layout

| Path | What | Ports to C++? |
|---|---|---|
| `spec/logic-spec.md` | the contract: RNG, generator, area run, save | yes, the spec |
| `content/` | grades, areas, stickers as plain JSON | yes, unchanged |
| `logic/core`, `logic/path` | pure GDScript (RefCounted, no nodes, no timers) | yes, line by line |
| `tools/ref/` | Python reference + vector generator | the C++ tests use the same vectors |
| `game/` | Godot scenes, drawing, input, sound, file IO | no, rewritten on SDL3 |
| `logic/fight`, `tests/fight` | owned by the fights thread | |
| `logic/bounce`, `content/bounce`, `tests/bounce` | Match Bounce boss fight; see `logic/bounce/README.md` | yes, physics included |

## Screen

The base viewport is 720x540 (the safe area) with stretch aspect `expand`, so a 16:9
screen shows 960x540, 16:10 shows 864x540 and 4:3 iPads show 720x540, all at the same
height. `game/main.gd` centers the 960x540 design space. Stretch mode is `canvas_items`
for crisp shapes; switch to `viewport` with integer scaling when pixel art arrives.

## Export notes

- Add `*.json` to "Filters to export non-resource files" in each export preset, or the
  content files are left out of the build.
- Android/iOS: landscape (sensor) is set; renderer is GL Compatibility for older tablets.
- The Android back gesture never quits (`application/config/quit_on_go_back=false`)
  and does nothing on any screen. When the app goes to the background the save is
  written and the music held; it plays on when the app comes back (`game/app_life.gd`).

## Play log

`game/play_log.gd` appends one JSON line per answered question (stone, fight, duel,
boss: the question as shown, the right answer, the pick, right or wrong, seconds) and
per run event (run start, heart lost, restart, level cleared, fights and boss won or
lost, app paused and resumed) to `user://play_log.jsonl`. At about 1 MB it moves to
`play_log.1.jsonl`. It stays on the tablet; a parent report will read it later.

## Not in this phase

Match Bounce is played after the miniboss (and on its own with
`godot --path . res://scenes/bounce.tscn -- --grade=1`). Real art and voice,
Sapling and Oak generators, the parent area. The die is a real 3D cube projected in 2D
(`game/ui/die_view.gd`); pre-rendered tumble frames can replace its `_draw` later.

## Tablet build (Android)

`tools/android/build_apk.sh` exports a signed, sideloadable APK (arm64 and
armv7, landscape, touch only) from `export_presets.cfg`. The header of the
script lists what it needs. Always sign with the same keystore so a new APK
installs over the old one and keeps the save. The launcher icon is the robot
dragon, in `art/icon/`.

`tools/touch_check/touch_check.tscn` plays map, Roll and a rock pick (tap a
rock to select it, tap another to change, then tap Go) with
synthetic finger taps only and saves a still after each step:

    xvfb-run godot --path . --rendering-driver opengl3 --resolution 1024x768 \
        res://tools/touch_check/touch_check.tscn -- --out=/tmp/touch
