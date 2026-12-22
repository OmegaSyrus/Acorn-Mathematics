# Ten levels of arithmetic

Content version 4 has ten levels across five worlds. Each level visits Lava Caves, Crystal Mines, The Bog, Mushroom Forest and Space. The first three rolls revisit the preceding crossing where one exists. The next level opens after two worlds. Clearing all five completes the level. Levels 1–6 retain their existing hero and topper rewards. Levels 7–10 celebrate the five world trophies with the child's current hero.

| Level | What the child practises |
| --- | --- |
| 1 | Count dots and add more dice. |
| 2 | Take away red dots. |
| 3 | Switch between addition and subtraction. |
| 4 | Start at the first number and count on or back using the other dots. |
| 5 | See numbers and tappable dots together. Ellwynn continues counting after the miniboss and in fights. |
| 6 | Find a hidden number, then add matching dice to make equal groups. |
| 7 | Multiply two, three and four groups. Matching dice show how repeated addition relates to the equation. |
| 8 | Multiply four, five and six groups and find a missing factor. |
| 9 | Divide by sharing dots equally among two to six groups. |
| 10 | Mix divisors and practise the related multiplication facts in fights. |

Products and dividends go up to 24. Division is exact. The first factor counts groups. Tap the hint to see the groups, then tap to count by groups for multiplication or within one group for division. The solved equation appears after the answer. See [the recording review](voice-drop-in.md) for the new teaching prompts.

## Checkpoints and saves

The miniboss has four hearts and the boss has six. Winning the miniboss duel saves the crossing and plants a flag on the progress bar. It leaves the child's hearts unchanged. A lost duel still offers a retry. Running out of hearts on the path or losing an ordinary fight returns the child to the flag with three hearts. The same landing distances remain in place, opened chests stay empty and the crossing no longer qualifies for a perfect star. Before the flag a restart draws a new crossing from the beginning.

Save v2 retains the original 30 level IDs, previous marks, purchases and stars. A defeated miniboss is inferred from the saved position and encounter state. A pending duel gives no checkpoint. New layouts include `run.layout_cv = 4`. Older layouts keep their original distances and movement rules through resumes and returns to the flag. The prior `fact_rolls` flag distinguishes version 3 fact layouts from earlier layouts. Fights use the current level. Include both [version 2](../content/legacy_moves_v2.json) and [version 3](../content/legacy_moves_v3.json) movement data in exports.

## Backend handoff

Keep save and event version 2. Import the [manifest](contract/samples/manifest.json) for `cv=4` and its 50 level IDs. Use the explicit world and level mapping. The IDs for Level 10 are 20, 30, 40, 50 and 60. Regenerate the manifest with the final release build code before publishing it. Accept the optional local run field `layout_cv` and book levels through 10. The device keeps its own run.

Sync [skills.json](contract/skills.json) into ingestion, curriculum mappings and Grown-ups. Use the skill on each answer because a warm-up, a resumed path or a previous version may ask different questions at the same level ID. Preserve historical events.

| Skill | Event op | Example q | Right answer |
| --- | --- | --- | --- |
| `multiply.within24` | `mul` | 6 × 4 = ? | 24 |
| `missing_factor.within24` | `factor` | 5 × ? = 20 | 4 |
| `divide.within24` | `div` | 24 ÷ 4 = ? | 6 |

Single-die crossings use `op=count` and `skill=count.to6`. Repeated subtraction such as `6 - 2 - 1 = ?` uses `sub.within6`. Mixed signs such as `5 + 6 + 5 - 5 = ?` use `addsub3.within20`. Accept UTF-8 × and ÷. The `dice` array holds the known factors or divisor. Boss duels use `where=boss` and minibosses use `where=duel`. The [event schema](contract/schemas/event.v2.schema.json) supports the default `fights=level` and the two debug settings. A `checkpoint` event carries `pos` and `attempt`.

## Release retest

- Run the full [battery](test-battery.md) against the integrated build. Confirm the export includes both legacy layouts and all approved voice files.
- On phones and tablets, try the Level 10 picker, count forwards and backwards in Levels 4–5 and check the division and multiplication hints. Drag to 24 in Space. Listen for cue timing, tapped counts, boss intros and wrong-answer reveals.
- Upgrade a previous installation during a Level 4–6 crossing. Close and reopen before the duel and after the flag. Lose the remaining hearts, resume, finish the world and start a fresh layout. Check stars, marks, currency, purchases, trophies and the Level 10 celebration.
- In the separate family acceptance run, verify opted-in answers, warm-ups, boss events, offline replay and historical records in Grown-ups.
