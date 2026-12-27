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
- Pixie and the Hedley Kow are drawn facing left too (Terrence 2026-12-21:
  they faced away from the hero); both are in `FACES_LEFT` now.

## Hero clips and hand repairs (2026-12-22)

Every hero with every weapon has an attack and a hit clip, 8 frames each, in
`art/heroes/clips/<hero>/<weapon>/`, listed in `content/hero_swings.json`.
`tools/art/hero_clips.py` makes them; its header lists the commands.

- **Look at every frame at full size before calling a clip done.** On a small
  contact sheet the griffin's fifth limb, missing heads and doubled staffs all
  looked fine.
- The griffin has four limbs: two hind legs, the yellow front foot, and the
  brown front leg that holds the weapon. With a one-handed weapon only three
  feet touch the ground. The shop drawing used to have a fifth, and PixelLab
  copied it into the key poses.
- Repairs are kept in `tools/art/clip_fixes.json` and applied by
  `tools/art/clip_fix.py`: rub out a limb, cut or patch a region, or hold a good
  frame over a broken one. `hero_clips.py build` applies them again by itself.
- To animate one clip again from its own ready frame, use `hero_clips.py redo`
  (about 6 PixelLab generations). Its wording asks for a flinch and "nothing
  else appears", which gave far fewer bursts over the hero than "a heavy blow
  lands on the chest".

### The bow shot, from PixelLab key poses (2026-12-27)

Terrence: "some of our bow animations are a bit weak". The 12-22 shot cut every
pose out of PixelLab's first eight bow frames, so the body never moved and the
bow hardly bent. `tools/art/bow_keys.py` replaces it for every hero in
`tools/art/bow_keys.json`:

- `bow_keys.py key HERO nock|full|pull|loose` asks edit-images-v2 for one real
  pose made from the ready frame (pull is made from full): the hand at the
  string, the half draw, the full draw with the bow bent hard, and the release
  with the back hand flung open. Kept in `tools/art/bow_keys/HERO/`.
- `bow_keys.py hit HERO` animates the hit reaction again from the ready frame
  with the bow kept upright (the first takes let it fall flat into a stick).
- `bow_keys.py build [HERO ...] [--sheet DIR]` lines each key up on the ready
  frame by the feet, puts it on the hero's colours, draws the arrow at "hand"
  (and the string, unless PixelLab's own is kept with `"string": false`), takes
  PixelLab's broken strings off the release and hit frames and draws whole ones,
  and writes 9 attack frames + 8 hit frames. The grid can grow up and left for
  the raised bow; `ready_anchor` in hero_swings.json keeps the old anchor so a
  rebuild gives the same result.
- `"hit_wide": true` also clears white flashes PixelLab drew along the bow.
- Cost: about 25 generations a key and 48 a hit clip, ~150 a hero.

Do not run `bow_draw.py` for a hero listed in bow_keys.json: it would put the
old shot back.

### The bow shot (2026-12-22)

Terrence: "fix the bow draw frames so the character draws the bow then
releases ... let the shot play longer than the other animations." The bow's
attack clip has 10 frames instead of 8: ready, half, nock, pull1, pull2, full,
aim, loose, after, settle. It plays for 1.3 s (a sword swing takes 0.5 s) and
the arrow leaves at 0.9 s.

- `tools/art/bow_draw.py` draws it, with a pose list per hero in
  `tools/art/bow_draw.json`. It cuts the poses from PixelLab's own eight frames
  (`tools/art/bow_src/<hero>/`) and draws the string, the arrow and the bend of
  the bow itself. `--sheet DIR` writes a contact sheet and leaves the game alone.
- In `content/hero_swings.json` a clip can have an `order` (which frame each
  step shows), `release` (the step where the arrow leaves), `load` (steps played
  when the hero gets ready to shoot) and `shot` (where the arrow starts).
- Run `bow_draw.py HERO` again after `hero_clips.py build` or `clip_fix.py`
  touched a bow clip: they write the old eight attack frames. If the frames
  themselves changed, copy them to `bow_src` first and check the pose list.
- The griffin has no free hand, so he pulls the string with his beak.
- space_cat, lion, templar and phoenix got their clips on 2026-12-27 and
  have no pose list in `bow_draw.json` yet: their bow plays PixelLab's own
  eight frames, held by an `order` and `release` written by hand in
  `content/hero_swings.json` (the arrow leaves at 0.63 s).

Gryphon and bunny keep the older shot (`bow_draw.py`): it looked better than
the new one. The bunny's frames are then tidied with
`python3 tools/art/edge_clean.py bunny bow`; run that again if anything
rewrites them.

## Fight reaction clips (2026-12-21)

Terrence: "animate the enemies on hits and getting hit. Add low health phase
with similar animations." Every crossing monster, miniboss and Wisp has four
clips in `art/anim/<id>-<clip>.png`, listed in `content/fighter_anims.json`
and played by `game/fight/fighter_anim.gd`:

- `attack` (9 frames, lands on its `hit` frame), `hurt` (7), `low` (the
  tired loop in the low-health phase, 7 at 8 fps), `gloat` (7, after it hits
  the hero or the hero falls).
- Made from the still sprite with PixelLab `animate-with-text-v3`
  (`tools/art/pl_anim.py sprite out "action" --frames 8 --loop`; about 6
  generations each). The action names the way the art faces ("facing to the
  left ... the attack goes to the left" for `FACES_LEFT`), asks for "the same
  character design, colors and size, no glow or flash effects", and `--loop`
  passes the still as the last frame so the clip ends where it began.
- Two or three takes each; `tools/art/anim_strip.py` cleans the frames
  (alpha 0/255, no specks), crops them to one shared box and writes the strip
  plus its `anchor` (where the still's top-left sits in a frame, so frame 0
  lines up with the still pixel for pixel). Takes were picked by colour drift
  and by eye.
- Read frames left to right, then top to bottom. A strip wider than 2,048
  pixels wraps onto multiple rows without resizing the frames. Divide the
  texture width by the frame width to get the number of columns.
- Bosses are too big for the animator (256 px), so each has three single
  poses (`attack`, `hurt`, `low`) from `edit-images-v2`
  (`tools/art/pl_edit.py`, about 70-100 generations each), held for `hold`
  seconds. Their heads stay low, clear of the dice row.

Weapons (`weapons` in the same file, drawn by `game/fight/fight_fx.gd`): a
melee weapon lunges in on the clip's hit frame; a projectile (art in
`art/fx/proj/`, PixelLab Pro 32x32, flying right, mirrored in flight) flies
from the fighter's hand to the hero's shield (blocked: it glances off) or
body. Each names an impact style drawn in code and its sounds (`audio/sfx`).
Expressions are 32x32 PixelLab icons in `art/fx/emote/`.

### PixelLab effect strips (2026-12-27)

Terrence: "there are effects that are missing pixellations from pixellab ...
the pulsing heart or the fire blast from the surtling". The impacts, cast
flashes and heart effects that were drawn in code are now PixelLab VFX strips
(`POST /v2/vfx`, the "lite" artist, 1 generation each up to 128 px):

- `art/fx/impact/<weapon>.png`: one per enemy weapon in
  `content/fighter_anims.json`, where the blow lands. `art/fx/cast/<weapon>.png`:
  a flash at the hand for every thrown weapon (the Surtling's fire blast is
  `cast/fireball` + `impact/fireball`). `art/fx/hero/block.png` on a block,
  `art/fx/hero/<weapon>.png` where the hero's weapon lands, and
  `art/fx/heart/pulse.png` (the low-health heartbeat behind each heart),
  `break.png` (a lost heart from its crack on, at the heart's swollen size) and
  `gain.png` (+1 heart).
- Frames run left to right, 1:1, at the strip's own fps (12) stretched by the
  fight's SLOW. `content/fight_fx.json` lists frames, size, fps and `center`
  (the artist's anchor, where the effect sits on the hit point).
- Make one: `python3 tools/art/pl_vfx.py RAW_DIR/<group> <name> "description"`
  (say the canvas size, frame count, "plays once and ends empty", flat pixel
  colours, no blur); change one for 1 generation with `--effect ID
  --conversation-file F` from its `.result.json` and `.conversation.txt`.
  Then `python3 tools/art/fx_strip.py RAW_DIR art/fx --sheet sheet.png`.
  Raw results for the first set: project files `sum-dungeon/fight-fx-2026-12-27/`.
- `game/fight/fight_fx.gd` picks, in order: a family pack's own frames for
  that enemy (`ContentPack.effect`, pack v3), the PixelLab strip, then the old
  code-drawn style, so a missing file never breaks a fight.
- The art check counts no dust in these folders: their sparks fly apart on
  purpose.

## Shop weapons and answer art (2026-12-21)

- Held weapons: `art/weapons/<id>.png` (PixelLab Pro 64x64, staff 64x128,
  cleaned with `clean.py --outline`), drawn 1:1 by `game/ui/weapon_art.gd`.
  `GRIPS` = the art pixel in the hand, `POSES` = rest angle, swing angle and
  lift. The staff stands upright in the hand, crystal above the head.
- Answer art: `art/ui/answers/<weapon>.png` (PixelLab Pro 128x128) and the
  effect overlays made from them (lit leaves, cracks, frost, runes), drawn by
  `game/ui/answer_art.gd`. The basic shield keeps the studded shield.
- Clips: `tools/stills/weapon_stills.tscn -- --out=DIR --heroes=fox,turtle`.
