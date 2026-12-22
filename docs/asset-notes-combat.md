# Shield combat

Correct blocks and bashes build up to five steps of sparks within a fight. Bashes briefly hold the charge, shake the room and kick the active foe back. A victory bounces the monster into a larger burst. The HUD stays still. Includes monsters, Arena and miniboss duels including the Bog pair. Boss Bounce has separate gameplay.

All swaps are optional. After importing in Godot, drop-ins are picked up by `game/fight/shield_impact.gd` (`setup`, `draw`) and `game/fight/fight_screen.gd` (`_bash`, `_monster_collapse`). Keep filenames lowercase. For each row, the common stem replaces NAME in both paths below.

| NAME | Current effect or placeholder under art/ | Final particle | Final sound |
|---|---|---|---|
| lava_caves | Rising pixel streaks | Burning rock | Short eruption |
| crystal_mines | crystal/crystal-24.png, rainbow shards | Crystal shard | Chiming shatter |
| bog | ui/ball.png, teal spray | Mud bubble | Squishy plop |
| mushroom_forest | mushroom/half/cap-rose.png, bouncing caps | Bouncing mushroom | Spring boing |
| space | Spiral of pixel stars | Four-point star | Cosmic whoosh |

- Optional `art/fx/combat/NAME.png` is a single centred transparent pixel sprite, 24 × 24 px, drawn at native size. Use pale highlights for the world tint. No frames or animation sheet needed.
- Optional `audio/sfx/finish_NAME.ogg` replaces `audio/sfx/builtin/launch.ogg` at the start of the monster's victory bounce. One shot of 0.4–0.8 seconds, no dialogue or loop. Keep the tail clear of the existing poof and voice.
- Optional `audio/sfx/shield_bash.ogg` replaces the built-in block clang for bash only. Use a 0.1–0.25 second shield thump, no silence at the start. Pitch rises with the sparks.

Test with `godot --headless --path . res://tests/fight/impact_smoke.tscn`.
