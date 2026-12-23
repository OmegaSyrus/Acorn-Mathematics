# Sound effects

The game's sounds are played by id (`Beeper.play("gem")`, `game/beeper.gd`).

- **`audio/sfx/builtin/`**: the built-in sounds. Made by `tools/sfx/make_sfx.py`
  (synthesized from noise, sweeps and decaying partials; no samples, no
  third-party audio, nothing to license). Rerun it to remake them:
  `python3 -I tools/sfx/make_sfx.py` (or `... make_sfx.py roll gem` for some).
- **`audio/sfx/`** (this folder): drop-in replacements. A file named by the id
  replaces the built-in sound, e.g. `audio/sfx/win.mp3`. Several takes of one sound:
  `roll.ogg`, `roll_2.ogg`, `roll_3.ogg` (one is picked at random, never the same
  twice running). When an id has any file here, all its built-in takes are
  replaced. `.ogg`, `.wav` and `.mp3` all work; upper or lower case doesn't matter.
  Keep them short, mono and quiet at the start (no silence before the sound).

Rebuild the APK after adding a file.

## Reviewed sound effects

The [take list](../../tools/sfx/reviewed.md) identifies the ElevenLabs recordings
in this folder and in `audio/ambient/`. Keep these files separate from the
generated built-ins.

- `enemy_<monster>` plays once at fight entry, including the Arena. The game
  waits for playback and a short gap before Ellwynn introduces the fight,
  within the existing 1.28 second entrance. The Wisp pair shares one greeting.
- In the monster book, tap a portrait to hear the call, tap again for the
  original toy sound, and tap a third time for the world secret. Each tap
  stops the preceding reaction.
- `hero_<hero>` plays on equipping an owned hero or tapping the equipped
  card. Bolt's colors share `hero_robodragon`. A 950 ms gap limits repeats.
  Purchases keep the purchase chime and Ellwynn's line.
- `weapon_<weapon>` plays on a block for shields, release for bow and
  boomerang, healing for the staff and impact for the other weapons.
  `weapon_bow_draw` marks a successful draw.
- `buy`, `chest_open` and `heart` replace the matching built-ins. `equip`
  marks non-hero equipment, `checkpoint` follows a miniboss and `trophy`
  marks a new boss clear. Replays keep `win`.
- `audio/ambient/<world>.ogg` loops under the world playlist. The bed pauses
  with the game, ducks with Ellwynn and stops for boss themes and menus.

## The built-in ids

| id | takes | what it is | where it plays |
| --- | --- | --- | --- |
| `roll` | 3 | two dice tumbling in a wooden tray | every dice roll (`Beeper.roll()`) |
| `hop` | 3 | a soft cartoon spring up | the dragon hops (not wired yet) |
| `land` | 2 | a padded landing on stone | the dragon lands (not wired yet) |
| `stone_pick` | 2 | a bright wooden tick | a stone is chosen; shop tabs and items |
| `tap` | 1 | a soft button pop | buttons: difficulty, level, toggles, PIN keys, Back |
| `nope` | 1 | a low muted knock | a button with nothing else to pick |
| `sink` | 1 | a wobbly gulp and two bubble pops | a wrong stone, the slime sinks (`Beeper.blorp()`) |
| `chest_open` | 1 | a creak, a clunk, a little shimmer | a chest opens |
| `gem` | 1 | a crystal chime (C6; climbs per gem) | each gem from a chest (`Beeper.gems(n)`) |
| `coin` | 1 | a small bright clink (climbs per gem) | each gem poured into the boss bucket |
| `bucket` | 1 | a wooden thunk with gems clattering | the boss bucket starts filling |
| `heart` | 1 | a sparkling run up and a warm swell | a heart picked up |
| `heart_land` | 1 | a soft pop and a warm ding | the heart lands in the row |
| `block` | 2 | a round shield clang | legacy block and shield bash fallback |
| `hit` | 2 | a friendly padded bonk | ranged and staff impacts |
| `poof` | 1 | a puff of smoke and a sparkle | a monster beaten (not wired yet) |
| `win` | 1 | a bright jingle up to a held chord | boss replay victory |
| `good` | 1 | three quick rising notes | right answers (`Beeper.good()`) |
| `wrong` | 1 | two soft notes stepping down, never a buzz | `Beeper.bad()`; can't buy yet |
| `door` | 1 | a creak, a breath of air, a rising shimmer | the fight door (not wired yet) |
| `buy` | 1 | coins clink, then a ta-da | shop purchase fallback |
| `select` | 1 | a bright little ding | an item picked in the shop |
| `crack` | 1 | small brittle snaps over a thunk | a shield cracks; a heart breaks |
| `miss` | 1 | a swish of air | a swing misses |
| `peek` | 1 | a tiny glint | a die peeks |
| `lantern` | 1 | a soft puff | the lantern goes out |
| `reveal` | 1 | a rising shwing | a hidden space shows what it holds |
| `count` | 1 | one marimba note, A4 | counting: climbs a major scale per number (`Beeper.count(n)`) |
| `mallet` | 1 | a soft mallet note, A4 | any other `Beeper.tone(freq, ...)`, at that pitch |
| `warble` | 1 | a falling, wobbling note | the last boss heart, time slows (`Beeper.warble()`) |

A replacement for `count`, `gem`, `coin` or `mallet` should be one clear note at
the pitch named above (A4 = 440 Hz, C6 = 1046 Hz): the game plays it higher for
each number or gem.

"Not wired yet" means the sound is ready but no screen plays it yet.

## Fight reactions (2026-12-21, ElevenLabs sound generation)

Played by `game/fight/fight_screen.gd` through `content/fighter_anims.json`
(each weapon's `sound_cast` / `sound_hit`) and the streak and low-health code.

| id | what it is |
|---|---|
| `throw_whoosh`, `fireball_cast`, `magic_zap`, `light_beam`, `mist_puff` | a shot leaves the monster |
| `fire_impact`, `rock_impact`, `crystal_impact`, `wisp_impact`, `splash_impact`, `sparkle_impact`, `mud_splat`, `star_impact` | a shot lands |
| `bite_chomp`, `claw_swipe`, `club_bonk`, `pickaxe_clang`, `punch_whump`, `horn_charge` | a melee weapon lands |
| `monster_ouch`, `monster_laugh`, `monster_pant`, `low_heart` | the monster is hit, gloats, tires; its low-health phase begins |
| `streak_1`, `streak_2`, `streak_3`, `streak_max`, `streak_lost` | the answer streak grows (2, 3, 4+ and every 5th) or puffs out |
