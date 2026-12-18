# Acorn Mathematics · Art and audio checklist

**Ready to play with the current assets.** Every file below is optional. The game uses the original sprites, built-in sounds and code-drawn effects until replacements are imported. You can add one file at a time. The full wish list has 40 PNGs, 50 sound effects and 7 Ellwynn clips.

## First batch I would make

Start with the shield bash, the five finishing sounds and the two fanfares. These eight sounds cover every world and keep the workload small. Then try the five Monster Book jokes with the children before commissioning individual monster calls or animation strips.

1. Use the exact project-relative paths below. Create missing folders. Keep existing assets in place, especially `audio/sfx/builtin/`. Leave effects unlooped and trim leading silence. Keep the effects quieter than Ellwynn.
2. For PNGs, use transparent backgrounds and the existing pixel scale. Keep frames on a single row with no gutters. The references in the portrait table link to the existing art.
3. Import the files by opening this project in Godot and letting the file scan finish. Restart the running game to refresh the texture and audio caches. Rebuild the APK for Android. The game discovers the files automatically.
4. To return to a placeholder, move the optional replacement out of its listed folder and reimport. There is no need to edit a scene, script or save.

## Combat

[Particle references, timing and sound fallbacks](asset-notes-combat.md) · [Battle effects](../game/fight/shield_impact.gd) · [Sound triggers](../game/fight/fight_screen.gd)

- [ ] `audio/sfx/shield_bash.ogg` · 0.1–0.25 s. Short, satisfying thump with a metal edge. The game raises the pitch slightly on consecutive correct answers.

Use one 24 × 24 transparent sprite per world and one 0.4–0.8 s sound. The game animates and tints each particle. These play in shield combat, including Arena and miniboss duels. The separate Bounce boss game keeps its own effects.

| Look and sound | Particle | Finishing sound |
|---|---|---|
| Burning rock and little eruption | `art/fx/combat/lava_caves.png` | `audio/sfx/finish_lava_caves.ogg` |
| Crystal shard and chiming shatter | `art/fx/combat/crystal_mines.png` | `audio/sfx/finish_crystal_mines.ogg` |
| Mud bubble and a wet plop | `art/fx/combat/bog.png` | `audio/sfx/finish_bog.ogg` |
| Mushroom cap and springy boing | `art/fx/combat/mushroom_forest.png` | `audio/sfx/finish_mushroom_forest.ogg` |
| Four-point star and cosmic whoosh | `art/fx/combat/space.png` | `audio/sfx/finish_space.ogg` |

## Hero, rewards and surprises

The four hero effects use existing boss trophies on the active profile. One trophy adds a spark, five add a trail, fifteen add a halo and thirty add a second orbit. These follow the equipped hero on the map, crossings and shield fights. The Level reveal uses the five existing currency icons and the newly unlocked hero. No new costume sheets, currency art or fireworks sprites are needed.

| Sound | Direction | Where to check |
|---|---|---|
| `audio/sfx/level_fanfare.ogg` | 1–1.5 s, ascending flourish over the menu music, leave room for gem chimes | First completion of Levels 1–5 |
| `audio/sfx/level_finale.ogg` | 1.5–2 s, a fuller variation with a clear final chord | First completion of Level 6 |
| `audio/sfx/hero_sneeze.ogg` | 0.3–0.6 s, comic puff | Tap the exposed head of the map hero three times, less than a second apart |
| `audio/sfx/golden_monster.ogg` | 0.3–0.5 s, bright discovery chime | A rare gold enemy appears on a crossing, roughly one in 32 encounters |

[Map celebration and hero taps](../game/world_map_screen.gd) · [Hero effects](../game/ui/hero_flair.gd) · [Gold recolour](../game/ui/golden_monster.gd) · [Crossing triggers](../game/scroll_screen.gd). The gold encounter persists into the fight. It has ordinary rewards and difficulty. A crossing answer of 15 or higher gives the hero a little hop.

### Optional Ellwynn recordings

One spoken line after the reveal, then one specific to the Level just completed. The existing L3 fallback cheers and unrecorded L4 takes stay quiet. Keep these short enough to finish before the child chooses a world. [Voice import and mouth tracking](voice-drop-in.md).

| File | Suggested line |
|---|---|
| `audio/voice/lines/L3.mp3` | “You did it!” |
| `audio/voice/lines/L4.mp3` | “Level one complete. Here comes Leo!” |
| `audio/voice/lines/L4_2.mp3` | “Sir Tam is ready to play!” |
| `audio/voice/lines/L4_3.mp3` | “You found Blaze!” |
| `audio/voice/lines/L4_4.mp3` | “Black Bolt is yours!” |
| `audio/voice/lines/L4_5.mp3` | “You unlocked Plum Bolt!” |
| `audio/voice/lines/L4_6.mp3` | “You beat Level six! Pink Bolt is ready!” |

## Collectible dice

[Skin colours, shop prices and animation directions](asset-notes-dice.md) · [Strip loader](../game/ui/dice_effects.gd) · [Landing sound](../game/ui/die_view.gd)

Use **1280 × 160 PNGs**, eight 160 × 160 frames over 0.65 s. Place effects around a 96 × 96 die centred at (80, 80). Leave the central 68 × 68 clear. Do not draw the die, pips, numerals or shadows below the die. Use a transparent last frame. Sounds are 0.2–0.4 s. Preview in the shop, then roll. Red subtraction dice stay clear.

| Shop item and effect | Strip | Sound |
|---|---|---|
| Gold · sparkles | `art/dice/fx/gold.png` | `audio/sfx/dice_gold.ogg` |
| Steel · lightning | `art/dice/fx/lightning.png` | `audio/sfx/dice_lightning.ogg` |
| Blue gem · frost | `art/dice/fx/frost.png` | `audio/sfx/dice_frost.ogg` |
| Green gem · dragon fire | `art/dice/fx/dragon.png` | `audio/sfx/dice_dragon.ogg` |
| Night · ghost wisps | `art/dice/fx/ghost.png` | `audio/sfx/dice_ghost.ogg` |
| Lava · embers | `art/dice/fx/lava.png` | `audio/sfx/dice_lava.ogg` |
| Rainbow · arc | `art/dice/fx/rainbow.png` | `audio/sfx/dice_rainbow.ogg` |
| Galaxy · stars | `art/dice/fx/galaxy.png` | `audio/sfx/dice_galaxy.ogg` |

## Monster Book

[Portrait behaviour and fallback sounds](asset-notes-book.md) · [Animation and sound loader](../game/ui/book_reaction.gd)

### Third tap on the same unlocked portrait

The joke animations are drawn in code. Each world takes one sound, 0.6–0.9 s.

- [ ] `audio/sfx/book_secret_lava_caves.ogg` · Fiery sneeze
- [ ] `audio/sfx/book_secret_crystal_mines.ogg` · Wobbly chime
- [ ] `audio/sfx/book_secret_bog.ogg` · Bubbly gulp
- [ ] `audio/sfx/book_secret_mushroom_forest.ogg` · Springy boing
- [ ] `audio/sfx/book_secret_space.ogg` · Launch whistle

### Individual portraits

These are the lowest priority. Each already moves and makes a sound. Each optional strip uses four frames over 0.42 s. Pose the character winding up, striking, following through and settling. Give it a short nonverbal call lasting 0.2–0.4 s. Match the crop in the book. A missing or incorrectly sized portrait strip uses the existing portrait.

**Fighters and minibosses** use 512 × 178 PNGs with 128 × 178 frames.

| Existing reference | Optional strip | Optional call |
|---|---|---|
| [blorp](../art/lava/blorp-idle.png) | `art/book/blorp.png` | `audio/sfx/book_blorp.ogg` |
| [craggy](../art/lava/craggy.png) | `art/book/craggy.png` | `audio/sfx/book_craggy.ogg` |
| [surtling](../art/lava/surtling.png) | `art/book/surtling.png` | `audio/sfx/book_surtling.ogg` |
| [mimic](../art/lava/mimic.png) | `art/book/mimic.png` | `audio/sfx/book_mimic.ogg` |
| [lava_miniboss](../art/lava/surtling-chief.png) | `art/book/lava_miniboss.png` | `audio/sfx/book_lava_miniboss.ogg` |
| [knocker](../art/crystal/knocker.png) | `art/book/knocker.png` | `audio/sfx/book_knocker.ogg` |
| [gem_dwarf](../art/crystal/gem-dwarf.png) | `art/book/gem_dwarf.png` | `audio/sfx/book_gem_dwarf.ogg` |
| [svartalf](../art/crystal/svartalf.png) | `art/book/svartalf.png` | `audio/sfx/book_svartalf.ogg` |
| [crystal_miniboss](../art/crystal/lantern-lord.png) | `art/book/crystal_miniboss.png` | `audio/sfx/book_crystal_miniboss.ogg` |
| [wispling](../art/bog/wispling.png) | `art/book/wispling.png` | `audio/sfx/book_wispling.ogg` |
| [nixie](../art/bog/nixie.png) | `art/book/nixie.png` | `audio/sfx/book_nixie.ogg` |
| [draugr](../art/bog/draugr.png) | `art/book/draugr.png` | `audio/sfx/book_draugr.ogg` |
| [tiddy_mun](../art/bog/tiddy-mun.png) | `art/book/tiddy_mun.png` | `audio/sfx/book_tiddy_mun.ogg` |
| [bog_miniboss](../art/bog/wisp-pair.png) | `art/book/bog_miniboss.png` | `audio/sfx/book_bog_miniboss.ogg` |
| [pixie](../art/mushroom/pixie.png) | `art/book/pixie.png` | `audio/sfx/book_pixie.ogg` |
| [hobgoblin](../art/mushroom/hobgoblin.png) | `art/book/hobgoblin.png` | `audio/sfx/book_hobgoblin.ogg` |
| [boggart](../art/mushroom/boggart.png) | `art/book/boggart.png` | `audio/sfx/book_boggart.ogg` |
| [mushroom_miniboss](../art/mushroom/hedley-kow.png) | `art/book/mushroom_miniboss.png` | `audio/sfx/book_mushroom_miniboss.ogg` |
| [star_squirrel](../art/space/star-squirrel.png) | `art/book/star_squirrel.png` | `audio/sfx/book_star_squirrel.ogg` |
| [moon_hobgoblin](../art/space/moon-hobgoblin.png) | `art/book/moon_hobgoblin.png` | `audio/sfx/book_moon_hobgoblin.ogg` |
| [fenrir_pup](../art/space/fenrir-pup.png) | `art/book/fenrir_pup.png` | `audio/sfx/book_fenrir_pup.ogg` |
| [space_miniboss](../art/space/ratatoskr.png) | `art/book/space_miniboss.png` | `audio/sfx/book_space_miniboss.ogg` |

**Boss portraits** use 800 × 166 PNGs with 200 × 166 frames.

| Existing reference | Optional strip | Optional call |
|---|---|---|
| [lava_caves](../art/boss/skeleton-dragon.png) | `art/book/lava_caves.png` | `audio/sfx/book_lava_caves.ogg` |
| [crystal_mines](../art/crystal/knocker-king.png) | `art/book/crystal_mines.png` | `audio/sfx/book_crystal_mines.ogg` |
| [bog](../art/bog/jenny-greenteeth.png) | `art/book/bog.png` | `audio/sfx/book_bog.ogg` |
| [mushroom_forest](../art/mushroom/green-man.png) | `art/book/mushroom_forest.png` | `audio/sfx/book_mushroom_forest.ogg` |
| [space](../art/space/fenrir.png) | `art/book/space.png` | `audio/sfx/book_space.ogg` |

## Check after importing

From the project root, run the relevant scene with Godot 4. These checks use in-memory profiles. They verify behaviour. Listen to new clips and check readability on the target tablet as well.

```powershell
godot --headless --path . res://tests/fight/impact_smoke.tscn
godot --headless --path . res://tools/dice_check/dice_check.tscn
godot --headless --path . res://tools/book_check/book_check.tscn
godot --headless --path . res://tools/reward_check/reward_check.tscn
```
