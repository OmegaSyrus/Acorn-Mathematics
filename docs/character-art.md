# Character art rules

Terrence 2026-12-21: "polish and refine all characters for quality. We need
characters to match poses and prepare for weapons getting integrated. like the
shield, it's just a kind of weapon ... clean up the pixel artifacts ... the
same pixel resolution and ... a consistent style."

## The grid

- 1 art pixel = 1 unit of the 960x540 frame (`Look.CHAR_PX`). Characters and
  weapons are never scaled. A character that must be bigger or smaller gets
  new art at that size.
- No half-see-through pixels (alpha is 0 or 255), no stray dots, no single
  pixel spurs, 1 px of empty border around the body.
- `tools/art/audit.py` prints the numbers for every character sprite;
  `tools/art/clean.py in.png out.png --outline` fixes them (it also closes the
  dark outline). `tests/test_character_art.gd` fails the build on soft pixels,
  a hero outside the height band, or a hero with no grip.

## Heroes (shop and default)

- Body 104 to 118 px tall (the test allows 100..120). Chibi.
- Side 3/4 view facing RIGHT, ready stance, feet flat.
- The FRONT arm reaches forward at chest height with an EMPTY open hand or paw:
  the grip hand. The back arm hangs relaxed. Nothing is held in the art.
- One closed dark outline, cel shading lit from the top left.
- Made with PixelLab Pro `/generate-image-v2` at a 160x160 canvas (4 takes a
  call), `style_image` = `hero-style-master-fox-160.png` (project files,
  `sum-dungeon/char-art/`), the old sprite as a `reference_image` ("the same
  character"), prompt tail:

  > full body side view facing right, standing in a ready stance, front arm
  > raised forward at chest height with an EMPTY open hand ready to hold a
  > shield, other arm relaxed at side, holding nothing, feet flat on the
  > ground, clean 1-pixel dark outline, soft cel shading lit from top left,
  > kids game sprite

  then `tools/art/clean.py --outline`, and `tools/art/half.py` for the
  half-size crossing twin in `art/heroes/half/`.
- Bolt (`art/lava/robodragon.png`) keeps blue-grey body shades so the Bolt
  colours (`Look.painted`) still work, and the crossing's worried brow is
  placed over its eye in `scroll_screen._draw_worried`.

## Weapon slots

- `content/rigs.json`: per hero art (file base name), `grip` = the centre of
  the grip hand in art px from the sprite's top-left.
  `python3 tools/art/find_grip.py art/heroes/<id>.png` measures it; check it
  with `tools/stills/hero_rig_stills.tscn`.
- `content/weapons.json`: per weapon, `art` (1:1), `grip` (the art pixel the
  hand holds), `raise` (units it moves forward/up when raised to block or
  bash; it never grows) and `layer` (`front` or `back` of the body).
- `game/ui/rig.gd` draws it: `Rig.draw_weapon(canvas, sprite_rect, art_size,
  raise, tint)`. `Rig.weapon_id` is the weapon in hand (the studded shield for
  now, the pre-#73 design redrawn 1:1, Terrence 2026-12-21; the shop can set it later).
- A new weapon is art at hero scale (the shield is 34x40), drawn upright, plus
  one line in weapons.json. Raw shield takes for shop variants are in project
  files `sum-dungeon/char-art/weapons-raw/`.

## Monsters

- Same grid and clean-up as heroes. Monsters may face either way;
  `WorldTheme.FACES_LEFT` lists the ones drawn facing left.
- Ghosts (wispling, Wisp King and Queen) keep their soft glow edges: cleaned
  without `--outline`.
- Crossing monsters about 100 to 200 px tall, minibosses up to about 225.

## Shop weapons and answer art (2026-12-21)

- Held weapons: `art/weapons/<id>.png` (PixelLab Pro 64x64, staff 64x128,
  cleaned with `clean.py --outline`), drawn 1:1 by `game/ui/weapon_art.gd`.
  `GRIPS` = the art pixel in the hand, `POSES` = rest angle, swing angle and
  lift. The staff stands upright in the hand, crystal above the head.
- Answer art: `art/ui/answers/<weapon>.png` (PixelLab Pro 128x128) and the
  effect overlays made from them (lit leaves, cracks, frost, runes), drawn by
  `game/ui/answer_art.gd`. The basic shield keeps the studded shield.
- Clips: `tools/stills/weapon_stills.tscn -- --out=DIR --heroes=fox,turtle`.
