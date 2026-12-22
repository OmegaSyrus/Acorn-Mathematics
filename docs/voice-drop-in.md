# Dropping in Ellwynn's lines, sounds and songs (Phase 3)

The game discovers recordings by filename. The production list is used
for review and verification only.

## Listen to the recorded lines

The ten-level game uses 252 selected Bubbles clips. The production list in
`tools/voice/production.json` records each approved script, any direction,
the ElevenLabs prompt and selected generation, the game path and its SHA-256.
The game loads local audio. It needs no ElevenLabs connection.

Run `python -I tools/voice/check_lines.py --production` to check those files.
The default catalog check also lists T14, P11 and D6, legacy cues outside
this recording pass. Keep the original answer files as fallbacks.

## Review the script and performances

Run `python -I tools/voice/build_review.py` from the game root. Open
`.godot/Ellwynn-recorded-review.html` locally. This portable file embeds
the active recordings. Keep it out of the game package. The checklist
starts with the ten-level math and checkpoint prompts, then covers the
other live cues, separate answers and counting numbers. D4 and D5 include
the specific miniboss encounters that trigger them. The old post-duel door
recording P9 is excluded. T12 remains the end-of-crossing door prompt.

Approve a script for recording, edit and approve a rewrite, or decline
to leave the existing audio alone. **Save decisions** exports a JSON
file with the complete review and a `recordingList` limited to approvals
and confirmed rewrites. Drafts and pending takes stay out of that list.
Use **Director’s notes** on each take to describe tone, emphasis, pauses or pace.
Notes persist independently of approval. Approved takes carry an optional
`direction` field alongside `text`. Only `text` contains words to speak.
**Import decisions** restores the matching review. Keep the exported file
when moving browsers or rebuilding the checklist. The tool runs offline
and never generates audio. Check the voice in ElevenLabs before recording.

The recorded checklist keeps its decisions separate from the earlier script
review. It includes the approved wording and director’s notes. Update the
production list when selecting a replacement performance.

## Pacing checks

Optional reactions and routine instructions share an 8–12 second interval
between starts. The same cue waits 26–30 seconds. Leave 1.6 seconds after
speech before the next optional start. Requested repeats, number taps,
lessons and story introductions still play when needed. A missed answer
keeps the dice visible while the spoken count finishes.

On a tablet, try a fast bow fight and a slower crossing with a few wrong
answers. Check the transition from a miniboss introduction to its lesson,
the checkpoint, and the boss to map transition. Tap the map title for the
world prompt after a win. Listen with music on and try rapid pip taps.

## Ellwynn's lines

1. Record the line (ElevenLabs, voice Bubbles `cl7Lq9M5lHPrBM5kbtI6`).
2. Name the file by its **cue id** from the lines sheet
   ("Ellwynn's lines: where she speaks"), and put it in **`audio/voice/lines/`**.
3. Optional: `python3 -I tools/voice/mouth_tracks.py` so her mouth follows the line
   exactly (without it, the mouth follows the loudness as it plays).
4. `python3 -I tools/voice/check_lines.py` shows what is covered and flags any file
   whose name matches no cue.
5. Rebuild the APK (`tools/android/build_apk.sh`).

| What | File names |
| --- | --- |
| One take | `T2.mp3` |
| More takes (she picks one at random, never the same twice running) | `P3.mp3`, `P3_2.mp3`, `P3_3.mp3` ... |
| The current introduction in one take | `M1.mp3` |
| A line per Level, after "Level complete" (L3) | `L4.mp3` (or `L4_1.mp3`) for Level 1, `L4_2.mp3` ... `L4_10.mp3` |
| A line per world (boss appears, boss beaten) | `B1-lava.mp3`, `B1-crystal`, `B1-bog`, `B1-mushroom`, `B1-space`; the same for `B2-...` |
| Cheerful numbers after a miss (already made; a file here replaces the old one) | `A0.mp3` ... `A24.mp3` |
| Plain counting numbers ("four", not "Four!") | `Q0.mp3` ... `Q24.mp3` (until they exist, counting uses the A takes) |
| The cheer after the number on a right stone (replaces "Woo-hoo!") | `C3.mp3`, `C3_2.mp3` ... |

`.mp3`, `.ogg` and `.wav` all work, and upper or lower case doesn't matter
(`t2.mp3` is T2).

The current dialogue cues, takes and fallbacks are in `content/ellwynn_cues.json`.
Regenerate it with `python -I tools/voice/make_cues.py`. The catalog includes legacy cues for compatibility.

### What plays before a line is recorded

Each cue has a fallback:

- **placeholder**: one of the three stand-ins ("Yay!", "Woo-hoo!", "Let's go!"),
  as before. Used for cheers: welcome, Play, Shop, chest, monster beaten, boss beaten.
- **stand-in voice**: the tablet's own text-to-speech reads a few plain words, mostly
  the words on screen ("Roll!", "Which stone is safe?"). This is only so a child can
  play and be taught before the real lines exist; the words are not Ellwynn's lines.
  **Debug > Voice** turns it off (then these cues are quiet).
- **quiet**: nothing.

As soon as a file with the cue's id is in the folder, it plays instead.

### Teaching prompts

The game remembers taught cues per child. **Debug > Teach again** clears
those flags for the active child. N12–N20 are quiet until recordings exist
and remain eligible for teaching when installed. The current roll determines
the cue. Addition, subtraction, mixed signs, count-on, missing factors and
sharing each have distinct prompts. Level 5 keeps number audio on for tapped
dots throughout the crossing and in fights.

R4 introduces the checkpoint after a miniboss win. R5 plays when the child
returns to the flag with three hearts. R3 still covers restarting at the
beginning. The checkpoint lines are quiet until recorded.

### Where the menus, map, shop and boss speak

| Screen | Cues |
| --- | --- |
| Who is playing? | K1 opens; K2 a child taps their picture (then the menu skips its welcome) |
| New child (Pick, Name, Yes) | K3 Pick step, K4 Name step; K5 saved, then the intro |
| Main menu | M1 first time, M2 later; M3 Play, M5 Shop, M7 Level; M6 back from the Shop (the welcome until M6 is recorded) |
| World map | P1 opens; P2 a locked world tapped. After a boss: L2 first clear, L1 a world opens, L5 a replay; a finished Level: L3 then L4 for that Level |
| Shop | P13 opens (after M5); S1 bought, S2 a grey Buy, S3 Use |
| Boss | B1 on arrival, B2 on victory, B3 on defeat and B4 for a big bucket of gems |

The grown-up screens (Grown-ups, PIN, Children, Edit, Reset, Debug) are silent:
she stops when one opens.

## Sound effects

Every sound has an id (`roll`, `gem`, `block`, `win`...). The list of ids, what
each sounds like and where it plays is **`audio/sfx/README.md`**.

1. Name the file by the sound's id and put it in **`audio/sfx/`**
   (not in `audio/sfx/builtin/`, which holds the built-in ones).
2. Rebuild the APK.

| What | File names |
| --- | --- |
| One sound | `win.mp3` |
| More takes (one at random, never the same twice running) | `roll.ogg`, `roll_2.ogg`, `roll_3.ogg` ... |

`.mp3`, `.ogg` and `.wav` all work, upper or lower case. A file here replaces all
the built-in takes of that id. Take the file out and the built-in sound comes back.
For `count`, `gem`, `coin` and `mallet`, give one clear note (A4 for `count` and
`mallet`, C6 for `gem` and `coin`): the game raises it per number or gem.

The built-in sounds are made by `python3 -I tools/sfx/make_sfx.py` (synthesized,
nothing to license).

## Music

Each world plays every song in its own folder, shuffled, never the same twice
running:

| Folder | Plays |
| --- | --- |
| `audio/music/menu/` | the main menu, looping |
| `audio/music/lava_caves/` | Lava Caves |
| `audio/music/crystal_mines/` | Crystal Mines |
| `audio/music/bog/` | the Bog |
| `audio/music/mushroom_forest/` | Mushroom Forest |
| `audio/music/space/` | Space |
| `audio/music/<world>/boss/` | that world's boss fight |
| `audio/music/boss/` | any boss fight whose world has no `boss/` folder |

A boss with no boss songs at all plays its world's songs. Any file name works (`.mp3`, `.ogg` or `.wav`). A world whose folder is empty plays the
Lava songs (and two such worlds share them, so the song carries on between them).
One menu song loops seamlessly; several menu songs shuffle. Suno exports `.mp3`,
which is fine as it is. Rebuild the APK after adding songs.
