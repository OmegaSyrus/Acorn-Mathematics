# World frames (2026-12-21)

Nine-slice frames for the fight's talk box ("Block!") and the enemy name
boxes, one per world. Made with PixelLab `create_ui_asset` (UI panel,
344x192 canvas, one unlabelled rounded-rect piece, the world's fight-room
palette passed as `palette`), cropped to the frame and cleaned of dust.
Slice margins and the overhang live in `game/ui/world_frame.gd`.

| World | File | PixelLab UI asset | Seed | Prompt words |
|---|---|---|---|---|
| Lava Caves | frame-lava.png | ed99e89c-d55f-4280-aef9-ca20c4979ad9 | 7101 | carved basalt, glowing ember cracks, molten gold trim, dark plum panel |
| Crystal Mines | frame-crystal.png | 42531a30-0072-4314-8c6a-67c45af2eb53 | 7102 | timber beams, iron brackets, violet crystal shards, dark slate panel |
| The Bog | frame-bog.png | 45feeb1b-b634-4db7-8050-33e3a94a3522 | 7113 | thin mossy peat wood and roots, duckweed, two wisp lights, black water panel |
| Mushroom Forest | frame-mushroom.png | 61bcd11f-2c1d-4579-aaa1-3b457ef53a28 | 7104 | oak bark and twigs, toadstool caps and leaves, deep moss panel |
| Space | frame-space.png | 14588a2c-dfad-46ae-94fe-29a06d65d8b3 | 7105 | silver moonstone, star gold rivets, tiny stars, indigo sky panel |

The first Bog take (8758d4ac-73dd-4ce7-8013-672f5a426cf6, seed 7103) filled the
canvas with a 25-35 px border, too thick for a 34 px name box; it was redone
smaller. Stills: `tools/stills/frame_stills.tscn`.

## Textured middles (2026-12-23)

Terrence: the "Bash again!" box was "still flat". Each frame's flat middle
is now see-through (flood-filled from the centre) and `fill-<world>.png`
is tiled under it at 2:1, inside the frame's `hole` in
`game/ui/world_frame.gd`. Fills are PixelLab pixflux 128x128 textures
(seeds 7201 lava, 7202 crystal, 7213 bog, 7204 mushroom, 7215 space),
blended toward the old panel colour so text still reads, then mirror-tiled
to 256x256 so they repeat without seams.
