# Multiplication and division in content version 3

The Level 5 and Level 6 rows of [the ramp](difficulty-ramp-proposal.md) apply to all five worlds. Levels 1–4 keep their release content. The three opening guesses still use the preceding crossing. The existing unlock after two worlds, automatic advance on first completion, five-world marks, replay rewards, rails and star track all stay in place.

## How to play

Lava 5 rolls matching dice, then shows the same roll as multiplication. The first factor counts groups. Crystal introduces numeral dice and Bog adds groups of four. Tap the hint under the equation for groups of dots. Each additional tap counts another group aloud. The Space boss asks for the missing second factor.

Level 6 starts by finding a missing factor and switches to exact division in the duels. Tap to share the total into groups, then tap to count dots in one group. The correct equation appears after an answer. Ellwynn uses the existing number recordings. The explanation is visual and there are no new voice files.

## Save compatibility

The 30 IDs and save v2 are unchanged. New Level 5 and 6 crossings store `run.fact_rolls = true`. Saved layouts without this flag keep their original stone questions, including warm-ups, until the attempt ends. The distances come from `run.answers`, so a future step of 19 in an old division-level save still needs its old draw rules. The loader uses [the v2 moves](../content/legacy_moves_v2.json) only for that attempt. Fights use current content. Restarting the crossing draws a new layout. Keep both content JSON files in exports.

## Backend handoff

Sync the game contract changes into the backend's canonical contract before shipping. Append the IDs in [skills.json](contract/skills.json), support them in ingestion, curriculum mappings and Grown-ups reports, and read the actual skill on each answer. The same level ID can represent older content, a warm-up, a resumed layout or a new question.

| Skill | Event op | Example q | Right answer |
| --- | --- | --- | --- |
| `multiply.within24` | `mul` | 6 × 4 = ? | 24 |
| `missing_factor.within24` | `factor` | 4 × ? = 20 | 5 |
| `divide.within24` | `div` | 24 ÷ 4 = ? | 6 |

Single-die crossings now send `op=count` and `skill=count.to6` for questions such as `3 = ?`. Repeated subtraction such as `6 - 2 - 1 = ?` uses `sub.within6`. Questions with both signs such as `5 + 6 + 5 - 5 = ?` use `addsub3.within20`. The red die never increases the subtotal. These skill IDs are already in the contract.

Keep event v2. Accept UTF-8 × and ÷. The `dice` array holds known factors or the divisor, with the total in `q`. Use `where=boss` for boss duels and `where=duel` for minibosses. Keep historical records intact. The [event schema](contract/schemas/event.v2.schema.json) adds the existing default `fights=level` to the two debug settings. See the [sample lines](contract/samples/play_log.v2.jsonl) and [manifest](contract/samples/manifest.json). Regenerate the manifest with the final release build code before publishing it.

## Release retest

- Run the full [battery](test-battery.md) on the integrated revision. The playthrough now taps group hints on stones, fights and both kinds of duel.
- On representative phones and tablets, check the equation, numeral peek, groups, spoken counts, wrong-answer reveal, and dragging to distant answers up to 24. Check the rails in Crystal, star offsets in Space and the related opening pair at Fenrir.
- Upgrade an installation with a Level 5 or 6 crossing in progress. Resume, leave, reopen and finish it. Restart and check the new questions. Verify stars, marks, currency, purchases, Level 6 unlock and the final reward.
- In a separate authorized family acceptance run, upload opted-in answers and verify all three skills, mixed warm-ups, boss events, offline replay and historical records in Grown-ups.
