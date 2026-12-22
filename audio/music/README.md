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
| `<world>/boss/` | that world's boss fight |
| `boss/` | any boss fight whose world has no `boss/` folder |

The Bog plays Woodland Waltz 1–4 during exploration and Forest Boss Battle
during boss fights. Mushroom Forest plays Woodland Boss Battle during
exploration and Mushroom Overgrowth during boss fights. The folder determines
the role even when the title includes “Boss”.

Crystal Mines has Crystal Cave Adventure, Cave of Curiosity, Cave of Curious
Gems and two Square Cave takes for exploration. Gem Boss plays during Crystal
Mines boss fights. Space has three Asgard's Floating Isles takes and Space Boss
Battle as its boss. Lava Caves uses Pixel Behemoth from the shared `boss/` folder.
The Suno tracks use Ogg Vorbis quality 3 to keep the APK small.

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
