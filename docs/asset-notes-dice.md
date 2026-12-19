## Collectible dice

The shop uses its three remaining card slots for Lava (35 brooches), Rainbow (45 leaves) and Galaxy (65 feathers). Five existing skins gained effects. The starter die is unchanged. The subtraction die stays red with no effects. Skin colours and prices live in `content/store.json`. Artwork for faces comes from `game/ui/dice_skins.gd`, including the six Rainbow colours. No face sheets or icons are required.

All eight effects work now with code-drawn accents and existing sounds in `audio/sfx/builtin/`. The following replacements are optional. For each row, use the exact base name in both file patterns below.

| Shop skin | Base name | Art direction | Current sound ID |
|---|---|---|---|
| Gold | gold | Golden glints and a metallic clink | coin |
| Steel | lightning | Blue-white forks along the sides, short electric snap | peg_mod |
| Blue gem | frost | Frost growing along the rim, light glass chime | gem |
| Green gem | dragon | Short upward flame puff and soft whoosh | launch |
| Night | ghost | Pale wisps and a breathy hiss. The die already fades while tumbling | whiff |
| Lava | lava | Embers above the cracked face, soft crackle | poof |
| Rainbow | rainbow | Six-colour arch and rising chime. Face colour already cycles per roll | reveal |
| Galaxy | galaxy | Blue stars moving along the rim, shimmering bell | lantern |

- [ ] Optional art at `art/dice/fx/<base>.png`. One 1280 × 160 transparent horizontal strip, eight 160 × 160 frames in 0.65 seconds. Use chunky 2 px pixels. Centre the 96 × 96 die at (80,80). Leave the central 68 × 68 and the area below the die clear for pips and numerals. Fade to transparent in frame eight. Do not bake in a die.
- [ ] Optional audio at `audio/sfx/dice_<base>.ogg`. One short, non-looping mono effect per theme, about 0.2–0.4 seconds. Avoid speech. The leading roll plays it at −9 dB.
- [ ] Import in Godot and restart. `game/ui/dice_effects.gd` discovers strips and `game/ui/die_view.gd` selects the sounds automatically. Check each effect on the shop card and a roll. Test a subtraction and a numeral cover. Run `godot --headless --path . res://tools/dice_check/dice_check.tscn` for the in-memory purchase and roll check.
