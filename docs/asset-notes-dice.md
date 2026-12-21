## Collectible dice

The shop has Lava (35 brooches) and Galaxy (65 feathers) dice. Rainbow was removed on 2026-12-21 (Terrence). Five existing skins gained effects. The starter die is unchanged. The subtraction die stays red with no effects. Skin colours and prices live in `content/store.json`. Artwork for faces comes from `game/ui/dice_skins.gd`. No face sheets or icons are required.

All eleven effects work now with code-drawn accents and existing sounds in `audio/sfx/builtin/`. The following replacements are optional. For each row, use the exact base name in both file patterns below.

| Shop skin | Base name | Art direction | Current sound ID |
|---|---|---|---|
| Gold | gold | Golden glints and a metallic clink | coin |
| Steel | lightning | Blue-white forks along the sides, short electric snap | peg_mod |
| Blue gem | frost | Frost growing along the rim, light glass chime | gem |
| Green gem | dragon | Short upward flame puff and soft whoosh | launch |
| Night | ghost | Pale wisps and a breathy hiss. The die already fades while tumbling | whiff |
| Lava | lava | Embers above the cracked face, soft crackle | poof |
| Electric | electric | Lightning bolts off the rim, zap. Idle: a spark jumps off the rim now and then | peg_mod |
| Void | void | A dark ring swells out, purple motes spiral in, deep whoosh. Idle: a breathing dark purple aura behind the die | whiff |
| Diamond | diamond | Star glints round the rim, glass twinkle. Face is see-through (look alpha 0.7). Idle: corner glints | gem |
| Bismuth | bismuth | Iridescent hopper-crystal bits pop outward, crystal chime. Idle: colour-shifting corner glints | reveal |
| Galaxy | galaxy | Blue stars moving along the rim, shimmering bell | lantern |

- [ ] Optional art at `art/dice/fx/<base>.png`. One 1280 × 160 transparent horizontal strip, eight 160 × 160 frames in 0.65 seconds. Use chunky 2 px pixels. Centre the 96 × 96 die at (80,80). Leave the central 68 × 68 and the area below the die clear for pips and numerals. Fade to transparent in frame eight. Do not bake in a die.
- [ ] Optional audio at `audio/sfx/dice_<base>.ogg`. One short, non-looping mono effect per theme, about 0.2–0.4 seconds. Avoid speech. The leading roll plays it at −9 dB.
- [ ] Import in Godot and restart. `game/ui/dice_effects.gd` discovers strips and `game/ui/die_view.gd` selects the sounds automatically. Check each effect on the shop card and a roll. Test a subtraction and a numeral cover. Run `godot --headless --path . res://tools/dice_check/dice_check.tscn` for the in-memory purchase and roll check.

The Electric, Void, Diamond and Bismuth strips (2026-12-21) are 640 × 80, saved 1:1 with solid pixels, and drawn at 2x; `dice_effects.gd` takes either size. They are made by a Python script kept with the project files (art-dice-2026-12-21/fx_strips.py). Always-on looks come from the store look's `idle` key (`aura`, `sparks`, `glints`, `sheen`); `alpha` makes a texture see-through while pips and outline stay solid. Stills: `tools/dice_check/new_dice_stills.tscn`.
