## Monster Book

Earned cards and boss portraits have a speaker badge. Tap once to see a lunge and hear a sound. Tap again to reverse the lunge. A third consecutive tap triggers the world's gag. No rush. Changing character or page resets the count. Unbeaten silhouettes stay locked.

The portraits use the existing `MONSTER_ART` and `boss_head` textures in [world_theme.gd](../game/ui/world_theme.gd). All effects work without new files. Optional upgrades are picked up automatically by [book_reaction.gd](../game/ui/book_reaction.gd) after Godot imports the files. Use the IDs exactly as shown.

| World | Card IDs | Boss ID | Third tap | Built-in sounds for normal / third tap |
| --- | --- | --- | --- | --- |
| Lava | `blorp`, `craggy`, `surtling`, `mimic`, `lava_miniboss` | `lava_caves` | Fiery sneeze | whiff / poof |
| Crystal | `knocker`, `gem_dwarf`, `svartalf`, `crystal_miniboss` | `crystal_mines` | Dizzy stars | peg / gem |
| Bog | `wispling`, `nixie`, `tiddy_mun`, `draugr`, `bog_miniboss` | `bog` | Sinks under bubbles | land / sink |
| Forest | `pixie`, `hobgoblin`, `boggart`, `mushroom_miniboss` | `mushroom_forest` | Bouncing mushroom chorus | hop / heart_land |
| Space | `star_squirrel`, `moon_hobgoblin`, `fenrir_pup`, `space_miniboss` | `space` | Launch through stars | launch / warble |

- [ ] **5 world gags.** Put a playful sneeze, wobbly chime, bubbly gulp, springy boing and space whistle in `audio/sfx/book_secret_<boss ID>.ogg` respectively. Aim for 0.6–0.9 s, no loop. For example, `audio/sfx/book_secret_bog.ogg`.
- [ ] **27 voices.** Give each of the 22 fighters and 5 bosses a 0.2–0.4 s nonverbal call in `audio/sfx/book_<ID>.ogg`. For example, `audio/sfx/book_blorp.ogg` for Blorp and `audio/sfx/book_lava_caves.ogg` for the Skeleton Dragon. Built-in fallbacks come from `audio/sfx/builtin/`. Never replace the shared sounds.
- [ ] **27 attack strips.** Use `art/book/<ID>.png` with four transparent frames in one row, no gaps. Make the pose wind up, strike, follow through and settle over 0.42 s. Cards take **512 × 178** PNGs with 128 × 178 frames. Boss heads take **800 × 166** PNGs with 200 × 166 frames. Match the book crop at native pixel size. Missing or incorrectly sized strips retain the existing movement. Gags stay procedural.

Run `godot --headless --path . res://tools/book_check/book_check.tscn` to exercise the 27 portraits, tab changes, locked state and Back with an in-memory profile.
