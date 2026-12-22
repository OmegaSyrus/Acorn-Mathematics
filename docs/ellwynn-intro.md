# Ellwynn in the game: main menu intro and cue plan (draft 2, 2026-11-06)

A plan. Only the three placeholder voice lines have been made (section 3). No art has been made.
The look and voice come from `/mnt/project-files/sum-dungeon/Ellwynn-Character-Bible.md`,
which wins if this page disagrees with it.

## 1. The rule: she is mostly a voice

Terrence, 2026-11-06: "she should generally be a voice". So during play she is
heard, not seen. She shows up on screen only at these moments:

| Moment | Seen? | What she does |
|---|---|---|
| Main menu, first visit | Yes, full body | Says hello and explains the game (section 3). |
| Main menu, later visits | Yes, full body, quiet | Stands in her spot. One short greeting. Tap her to hear the explanation again. |
| Enemy beaten | **Sometimes** (1 in 3, confirmed by Terrence 2026-11-07) | Her 96 px bust pops into the bottom-left corner for about 1.2 s with a quick cheer and pops out. The other times she only speaks, or says nothing. |
| Treasure chest opened | No, voice only | A short word of encouragement. Not every chest, so it stays special. |
| Region boss beaten | Yes, full body | She walks or slides in beside the hero and congratulates the player, with a longer line. This is her big moment. |
| Reading questions ("Which stone is safe?") | No, voice only | Reads the talk box text aloud. |
| Dots tapped on the crossing | No, voice only | Says the count with each tap (fights stay silent). Phase 2 (2026-11-28): she goes quiet once two monsters are beaten in that crossing (a restart counts afresh), with an optional line (`count_quiet`). `logic/core/count_help.gd`. |
| Wrong answer | Yes, the portrait top left | Phase 2: one second after the "Oops!" she counts on from the first die while its dots light ("four, then five, six, seven"), or back on a red die ("six, then five, four"). One die, a face-down die, a missing number, numeral or dark dice, or a count over 12 numbers: she just says the answer. Cues `count_then`, `count_back_then` (lines sheet K1 to K3). |

She never covers the dice tray, the stones or the Go button, and the child can
always keep playing while she talks: tapping on with the game cuts her line off.

## 2. Where she stands on the main menu

The main menu today is the map screen (`game/map_screen.gd`): "Lava Caves" at
the top, the grade button ("Acorn") in the middle at y 230, the green "Go"
resume button below it, and the purple Shop button bottom right (x 624..824).
The bottom left of the 4:3 band (x 120..380) is empty apart from the small
"stickers" text.

- **Her spot:** the full body (`ellwynn-fullbody-160x256.png`, the C2 final) standing
  bottom left, feet on the bottom edge, at about x 150..310, y 284..540. That is
  1 art pixel = 1 unit like every other character, never scaled. The stickers
  text moves up or right.
- **Idle:** a gentle 2 px bob, the locket glows on a slow pulse, and she blinks
  every 3 to 5 s (the blink frame in `art/ellwynn/`).
- **When the difficulty plan lands** (6 levels per world, its own thread), the
  level buttons should stay right of x 380 so her spot is kept. That thread
  owns the button layout; this plan only asks for the space.

### How she reacts to the buttons

| Tap | Her reaction | Line |
|---|---|---|
| A grade or level (Play) | Hops once and points the way | Sheet point M3 |
| Go (resume) | Hops once | Sheet point M4 |
| Shop | Leans toward it, locket flares | Sheet point M5 |
| Back from the Shop | Small wave | Sheet point M6 |
| Menu button (top right, in play) then Main Menu | Already standing in her spot when the map comes back | Sheet point M2 |
| Ellwynn herself | Turns to the child | Replays the explanation (M1) |

The hop, lean and wave are code motion on the one approved image (move, squash,
a tilt of a few degrees), so they cost nothing. Terrence, 2026-11-07: hops and leans are enough, so no new pose art is planned.

The two-tap rule still applies to the play buttons where it applies now, so a
tap on Play starts her line and the game swaps screens when the line ends or
after 1 s, whichever comes first.

## 3. Her lines: placeholders now, Terrence and Rachel write the real ones

Terrence, 2026-11-06: "we'll write the lines, you give us the situation and the
context, point by point". The situations are in the separate sheet
**`docs/ellwynn-lines-sheet.md`**, one point per moment, each with what is on
screen, what the child just did, how long the line can be, and how many
variants are worth having.

Until a point's real line is written, the game plays one of three generic
placeholders that fit any moment (generated 2026-11-06 in the Bubbles voice,
eleven_v4, 2 takes each, about 107 credits in all):

| Placeholder | Takes |
|---|---|
| "Yay!" | `yay-1.mp3`, `yay-2.mp3` |
| "Woo-hoo!" | `woohoo-1.mp3`, `woohoo-2.mp3` |
| "Let's go!" | `letsgo-1.mp3`, `letsgo-2.mp3` |

They are in `/mnt/project-files/sum-dungeon/ellwynn-intro/placeholder-voice/`.
Each sheet point falls back to a random placeholder while its own line is
missing, so lines can be swapped in one at a time as they are written and
generated. The explanation itself (M1) has no placeholder that makes sense, so
until it is written, tapping her just plays a placeholder.

A small queue keeps her lines from overlapping. During speech, the Music bus
cuts about 2 dB near 2.8 kHz (3 dB for answers and counting) and about 1 dB
around 500–700 Hz. These bands follow the bundled voice recordings. The EQ
fades in over 120 ms and out over 550 ms. The song's volume stays constant.


## 4. Talking: mouth frames

Terrence, 2026-11-06: the menu shows her full body, and the mouth frames are
drawn with PixelLab for now.

- **Done (2026-11-06):** four frames of the full body, all 160 by 256, in
  `art/ellwynn/` (copies in `/mnt/project-files/sum-dungeon/ellwynn-intro/mouth-frames/`):
  `fullbody-closed.png` (the approved C2 final, unchanged), `fullbody-mouth-half.png`,
  `fullbody-mouth-open.png` and `fullbody-blink.png`.
- **How they were made:** PixelLab Pro Flash inpaint on a 64 by 64 crop of her
  face, with only an 11 by 8 box over the mouth (or a 23 by 8 box over the eyes
  for the blink) allowed to change. Everything outside the box stays pixel for
  pixel the same, then the crop goes back into the full body. The changed
  pixels (36 to 128 per frame) were snapped to colours already in the full body,
  so the palette holds. Cost: 3 jobs at 5 generations, 15 of the 9,840 left this
  month. The 12 fixed details are untouched, because only the mouth and eyes changed.
- **Why not PixelLab's talking tool:** `create_vocal_animation` only works on a
  bust portrait and redraws the whole face, so the inpaint box was the safer way
  to keep the locked face.
- **The 96 px bust** (for the quick "yay" pop-in) has no mouth frames yet. The
  same method costs another 5 generations a frame when it is needed.
- **Timing:** each voice file gets a small mouth track made offline by a script:
  it measures the loudness of the audio every 1/15 s and picks closed, half or
  open. The track ships as a small JSON next to the audio, so the game just
  plays it back in time with the sound. The blink plays on its own timer.
- `talk-test.gif` in the shared folder shows the frames cycling as a rough check.

## 5. Voice: production steps and cost

**Voice:** ElevenLabs Bubbles, id `cl7Lq9M5lHPrBM5kbtI6`, model eleven_v4.
Save it to My Voices first, so the owner cannot withdraw it from under us.

**Steps (per line, as each one is written):**

1. Terrence and Rachel write the line for a sheet point.
2. Generate it with 2 takes. Terrence picks the take.
3. Trim silence, normalise loudness, and export as OGG for Godot (about 20 KB a line).
4. The script makes the line's mouth track (section 4).
5. The file goes in `audio/voice/ellwynn/<point>-<n>.ogg` and is listed in
   `content/ellwynn_lines.json`, replacing the placeholder for that point.

**Cost:** Terrence's ElevenLabs plan is about $20 a month (the Creator plan is
$22 with about 100,000 credits). Measured on 2026-11-06, a short line costs
14 to 20 credits a take, so the three placeholders with 2 takes each came
to about 107 credits, roughly 2 cents of the month's credits. The whole sheet
(about 60 lines, 2 takes each, plus retakes) should need at most about 3,000
credits, around 3% of one month, so **no extra spend beyond the plan he already
pays for**. The plan includes the commercial licence needed for Steam and Xbox.


## 6. Build order (once the questions are answered)

1. Ellwynn node with idle bob, blink and mouth track playback, using the four frames in `art/ellwynn/`.
2. Main menu spot, intro, replay, button reactions, save flag.
3. Voice queue and music ducking.
4. In-play cues: enemy "yay" pop-in, chest voice, boss congratulation, questions read aloud.
5. Generate each real line as it is written.


## 7. Questions for Terrence

Answered: the menu shows her full body and I draw the mouth frames with PixelLab
(2026-11-06); the quick "Yay!" pop-in shows on 1 in 3 enemy wins, and hops and
leans are enough with no new pose (2026-11-07).

1. **Chests:** should every chest get a voice line, or only some (the plan says most, not all)?
2. **Boss win:** should she appear full body beside the hero when a region's boss is beaten?
