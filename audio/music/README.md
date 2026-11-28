# Music

Each playlist is a folder. Drop song files in; no code or lists to edit.

| Folder | Plays |
| --- | --- |
| `menu/` | the main menu, looping |
| `lava_caves/` | Lava Caves |
| `crystal_mines/` | Crystal Mines |
| `bog/` | the Bog |
| `mushroom_forest/` | Mushroom Forest |
| `space/` | Space |
| `<world>/boss/` | that world's boss fight (and its Bounce mode replay) |
| `boss/` | any boss fight whose world has no `boss/` folder |

Songs today (2026-11-28, Terrence's Suno takes, re-encoded to `.ogg` q3 to keep the APK
small): Crystal Mines has Crystal Cave Adventure, Cave of Curiosity, Cave of Curious
Gems and two Square Cave takes; the Bog has two Woodland Waltz takes and Forest Boss
Battle as its boss; Mushroom Forest has Mushroom Overgrowth and Woodland Boss Battle as
its boss; Space has three Asgard's Floating Isles takes and Space Boss Battle as its
boss; Pixel Behemoth in `boss/` plays for the Lava Caves and Crystal Mines bosses.

- Any file name works; `.mp3`, `.ogg` or `.wav` (Suno's `.mp3` is fine as it is).
- A world plays every song in its folder in a random order, never the same song
  twice running.
- A world whose folder is empty plays the Lava Caves songs. Two such worlds share
  that list, so walking from one to the other doesn't restart the song.
- The menu loops: one song loops seamlessly; with several, they shuffle like a world.
- The folder names are the world ids in `content/worlds.json`. The `.gitkeep` files
  only keep the empty folders in git.

Rebuild the APK after adding songs (`tools/android/build_apk.sh`).
Code: `game/music.gd`.
