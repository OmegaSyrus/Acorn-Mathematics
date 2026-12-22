"""Writes content/ellwynn_cues.json, the list of every place Ellwynn speaks.

Source: the Claude Doc "Ellwynn's lines: where she speaks" (28 Nov 2026),
https://claude.ai/artifact/FfYQrhw48M3Eef5eJS5cHe . One row per cue id there.
Run: python3 -I tools/voice/make_cues.py   (then commit the json)

Fields per cue:
  id        the sheet's cue id; the drop-in files are named after it
  when      when it fires (from the sheet)
  need      "basic" or "later"
  versions  how many takes the sheet asks for (files id, id_2, id_3 ...)
  fallback  what plays while no file is dropped in:
              "placeholder"  one of the three stand-ins (Yay, Woo-hoo, Let's go)
              "tts"          the tablet's own text-to-speech reads `say`
                             (Debug > Stand-in voice turns it off)
              "quiet"        nothing
  say       stand-in words for "tts" (NOT Ellwynn's line; Terrence and
            Rachel write those). Mostly the words on screen.
  bubble    sight word shown in her bubble while it plays, or ""
  order     true: play every file in order (the intro), not one at random;
            Ellwynn.cue_take(id, n) plays one take of it (T14, L4)
  once      true: plays once per child, then never again (taught first turn)
  alias     the older code name, so say("intro") still works
"""
import json, os

P, T, Q = "placeholder", "tts", "quiet"
rows = [
 # id, need, versions, fallback, say, bubble, extra
 ("K1", "basic", 1, T, "Who is playing?", "", {'when': 'Who is playing? screen opens'}),
 ("K2", "basic", 3, P, "", "Hi!", {'when': 'A child taps their own picture'}),
 ("K3", "basic", 1, T, "Pick a picture!", "", {'when': 'New tapped: pick a picture'}),
 ("K4", "basic", 1, T, "Ask a grown-up to type your name.", "", {'when': 'The name box shows'}),
 ("K5", "later", 2, P, "", "Yay!", {'when': 'New child saved'}),
 ("M1", "basic", 7, T, "Hi, I'm Ellwynn! Tap Play to start an adventure, or Shop to spend your gems. Tap me to hear this again.", "", {'when': 'First time the menu opens, and each time she is tapped', 'order': True, 'alias': 'intro'}),
 ("M2", "basic", 3, P, "", "", {'when': 'Menu opens on a later visit', 'alias': 'welcome'}),
 ("M3", "basic", 3, P, "", "Go!", {'when': 'Play tapped', 'alias': 'play'}),
 ("M5", "basic", 2, P, "", "", {'when': 'Shop tapped', 'alias': 'shop'}),
 ("M6", "later", 2, Q, "", "", {'when': 'Back from the Shop'}),
 ("M7", "later", 1, Q, "", "", {'when': 'The child has picked a different level from the menu.'}),
 ("T1", "basic", 1, T, "Let's get across!", "", {'when': 'First crossing opens, hero on the shore', 'once': True}),
 ("T2", "basic", 1, T, "Tap Roll!", "Roll", {'when': 'The dice tray waits', 'once': True}),
 ("T3", "basic", 1, T, "Count the dots. Tap each dot to count it.", "", {'when': 'The die lands', 'once': True}),
 ("T4", "basic", 1, T, "Find the right answer and tap it!", "", {'when': 'First landing choice', 'once': True}),
 ("T5", "basic", 1, T, "Now tap Go!", "Go!", {'when': 'A stone is picked', 'once': True}),
 ("T6", "basic", 1, P, "", "Yes!", {'when': 'First right hop', 'once': True}),
 ("T7", "basic", 1, T, "That stone sank! You lost a heart. Keep going!", "", {'when': 'First missed landing before reaching a checkpoint.', 'once': True}),
 ("T8", "later", 1, T, "Gems! Spend them in the Shop.", "", {'when': 'First chest walked onto', 'once': True}),
 ("T9", "basic", 1, T, "A monster! Pick the shield with the right answer to block!", "", {'when': 'First shield fight. Pick the answer to block.', 'once': True}),
 ("T10", "basic", 1, T, "Your turn! Hit back!", "", {'when': 'First Shield bash turn', 'once': True}),
 ("T11", "later", 1, T, "A heart stone gives a heart back.", "", {'when': 'First heart stone reached', 'once': True}),
 ("T12", "basic", 1, T, "Tap the door!", "", {'when': 'A door opens at the far shore and leads to the boss.', 'once': True}),
 ("T13", "later", 1, T, "A big monster! Block it, just like before.", "", {'when': 'First miniboss with the basic shield, partway across the world.', 'once': True}),
 ("T14", "basic", 2, T, "Pick the number on the ball.|Drag to aim, then let go!", "", {'when': 'First boss fight, one take at a time (1: before the first pick, 2: before the first shot; taught as T14 and T14_2)', 'order': True, 'once': True}),
 ("T15", "later", 1, T, "Let's count!", "", {'when': 'First pip tap on a die', 'once': True}),
 ("T16", "basic", 1, T, "Pick the right answer to hit the monster. Get it wrong and you lose a heart!", "", {'when': 'First sword fight', 'once': True}),
 ("T17", "basic", 1, T, "Block once to bash twice!", "", {'when': 'Acorn Shield', 'once': True}),
 ("T18", "basic", 1, T, "Get two right in a row to shoot. Miss either one and you lose a heart.", "", {'when': 'Bow', 'once': True}),
 ("T19", "basic", 1, T, "Hit once, then get the next one right for a double hit!", "", {'when': 'Warhammer', 'once': True}),
 ("T20", "basic", 1, T, "Hit twice in a row to freeze the monster. Then your next mistake is safe.", "", {'when': 'Frost Wand', 'once': True}),
 ("T21", "basic", 1, T, "Every three hits heal a heart. You keep your lights between fights.", "", {'when': 'Magic Staff', 'once': True}),
 ("T22", "basic", 1, T, "Hit the monster on the way out and try for a free hit on the way back!", "", {'when': 'Boomerang', 'once': True}),
 ("P1", "basic", 1, T, "Pick a world!", "", {'when': 'World map opens'}),
 ("P2", "later", 1, T, "Locked! Beat the one before it first.", "", {'when': 'A world is still locked on this level.'}),
 ("P3", "basic", 2, T, "Roll!", "", {'when': 'Dice tray waits on a crossing'}),
 ("P4", "basic", 2, T, "Which {stone} is safe?", "", {'when': 'Dice landed, stones offered'}),
 ("P5", "basic", 1, T, "Roll again!", "", {'when': 'Roll the same guess again after a miss'}),
 ("P6", "basic", 1, T, "Go!", "", {'when': 'Far shore reached, golden arrow'}),
 ("P7", "basic", 2, T, "Block!", "", {'when': 'Fight: the monster swings'}),
 ("P8", "basic", 2, T, "Shield bash!", "", {'when': "Fight: the hero's turn"}),
 ("P9", "basic", 1, T, "Tap the door!", "", {'when': 'Fight won, door to go on'}),
 ("P10", "basic", 1, T, "Try again!", "", {'when': 'A miniboss or boss rematch. The child can try the fight again.'}),
 ("P11", "basic", 1, T, "Pick the number!", "", {'when': "Boss: pick the ball's number"}),
 ("P12", "later", 1, T, "No more balls. Tap Try, or Map.", "", {'when': 'Boss: out of balls (Try or Map)'}),
 ("P13", "later", 1, T, "Tap a picture, then tap Buy.", "", {'when': 'Shop opens'}),
 ("P14", "basic", 1, T, "Strike!", "", {'when': 'Sword roll'}),
 ("P15", "basic", 1, T, "Draw!", "", {'when': 'Bow draw'}),
 ("P16", "basic", 1, T, "Shoot!", "", {'when': 'Bow shot'}),
 ("P17", "basic", 1, T, "Bonus hit!", "", {'when': 'Boomerang return'}),
 ("P18", "basic", 1, T, "Frozen!", "", {'when': 'Frost protection'}),
 ("P19", "basic", 1, T, "Double hit!", "", {'when': 'Charged hammer'}),
 ("P20", "basic", 1, T, "Throw!", "", {'when': 'Boomerang throw'}),
 ("P21", "basic", 1, T, "Bash again!", "", {'when': 'Acorn extra bash'}),
 ("W1", "basic", 2, Q, "", "", {'when': 'Lava Caves crossing opens'}),
 ("W2", "basic", 2, Q, "", "", {'when': 'Crystal Mines crossing opens'}),
 ("W3", "basic", 2, Q, "", "", {'when': 'The Bog crossing opens'}),
 ("W4", "basic", 2, Q, "", "", {'when': 'Mushroom Forest crossing opens'}),
 ("W5", "basic", 2, Q, "", "", {'when': 'Space star track opens'}),
 ("W6", "later", 2, Q, "", "", {'when': "Warm-up done, the level's own math starts"}),
 ("N1", "basic", 1, T, "Two dice! Add them up.", "", {'when': 'Add two visible dice, with no red or missing die.', 'once': True}),
 ("N2", "later", 1, Q, "", "", {'when': 'Bigger numbers (the top goes up)', 'once': True}),
 ("N3", "basic", 1, T, "The red die takes away!", "", {'when': 'The first roll with a red die.', 'once': True}),
 ("N4", "basic", 1, T, "Three dice!", "", {'when': 'Three dice appear', 'once': True}),
 ("N5", "basic", 1, T, "The stones show their place.", "", {'when': 'Stars mark positions on the track', 'once': True}),
 ("N6", "later", 1, Q, "", "", {'when': 'Numbered guide stones in Crystal Mines', 'once': True}),
 ("N7", "later", 1, Q, "", "", {'when': 'Four dice appear', 'once': True}),
 ("N8", "later", 1, T, "One die is hidden. Find the missing number!", "", {'when': 'Missing die, starting in Lava 6', 'once': True}),
 ("N9", "later", 1, Q, "", "", {'when': 'Missing die in a different position, Crystal 6', 'once': True}),
 ("N10", "later", 1, Q, "", "", {'when': 'Take away across ten (Lava 6)', 'once': True}),
 ("N11", "later", 1, Q, "", "", {'when': 'Everything mixed (Mushroom 6, Space 6)', 'once': True}),
 ("C3", "basic", 4, Q, "", "", {'when': 'Optional cheer after a correct stone or combat answer. From 1 in 7 for mixed results to 1 in 4 after a streak of hits or misses.'}),
 ("C5", "basic", 4, P, "", "", {'when': 'Chest opened (2 in 3)', 'alias': 'chest'}),
 ("C6", "basic", 2, Q, "", "", {'when': 'Far shore reached'}),
 ("C7", "later", 2, Q, "", "", {'when': 'Star earned: crossing done with no heart lost'}),
 ("F1", "basic", 3, Q, "", "", {'when': 'A monster appears (Fight!)'}),
 ("F3", "basic", 3, Q, "", "", {'when': 'Hit blocked (sometimes)'}),
 ("F4", "basic", 2, Q, "", "", {'when': 'Took a hit, heart lost (before the number)'}),
 ("F5", "basic", 4, P, "", "Yay!", {'when': 'Monster beaten (pop-in 1 in 3)', 'alias': 'enemy'}),
 ("F6", "basic", 2, Q, "", "", {'when': 'The child lost an ordinary fight. They may already have a checkpoint.'}),
 ("F7", "later", 1, Q, "", "", {'when': 'Mimic chest snaps open'}),
 ("D1", "basic", 1, Q, "", "", {'when': 'Lava miniboss: Surtling Chief'}),
 ("D2", "basic", 1, T, "The Lantern Lord! Look at his dice.", "", {'when': 'Crystal miniboss: Svartalf Lantern Lord'}),
 ("D3", "basic", 1, T, "Two foes! They take turns.", "", {'when': 'Bog miniboss: Wisp King and Queen'}),
 ("D9", "basic", 1, T, "Look who’s here! The Hedley Kow!", "", {'when': 'Mushroom Forest miniboss on every level. Plays before D4 when the dice support counting on.'}),
 ("D10", "basic", 1, T, "Here comes Ratatoskr!", "", {'when': 'Space miniboss on every level. Plays before D5 when the dice can reveal dots.'}),
 ("D4", "basic", 1, T, "Count on! Start from the number, then count the dots.", "", {'when': 'Mushroom Forest miniboss, Levels 3, 4 and 6. Start at a numeral and add the visible dots.'}),
 ("D5", "basic", 1, T, "Tap a numbered die to see its dots.", "", {'when': 'Space miniboss, Levels 3, 4 and 6–10. A tap on a numbered die reveals its dots.'}),
 ("D6", "basic", 2, P, "", "", {'when': 'Duel won, door to the boss'}),
 ("D7", "basic", 2, Q, "", "", {'when': 'Duel lost, Try again button'}),
 ("D8", "later", 2, Q, "", "", {'when': 'Bog only: the King or the Queen is out'}),
 ("B1-lava", "basic", 1, Q, "", "", {'when': 'Boss appears: the Skeleton Dragon'}),
 ("B1-crystal", "basic", 1, Q, "", "", {'when': 'Boss appears: the Knocker King'}),
 ("B1-bog", "basic", 1, Q, "", "", {'when': 'Boss appears: Jenny Greenteeth'}),
 ("B1-mushroom", "basic", 1, Q, "", "", {'when': 'Boss appears: the Green Man'}),
 ("B1-space", "basic", 1, Q, "", "", {'when': 'Boss appears: Fenrir'}),
 ("B2-lava", "basic", 2, P, "", "Yay!", {'when': 'Skeleton Dragon beaten'}),
 ("B2-crystal", "basic", 2, P, "", "Yay!", {'when': 'Knocker King beaten'}),
 ("B2-bog", "basic", 2, P, "", "Yay!", {'when': 'Jenny Greenteeth beaten'}),
 ("B2-mushroom", "basic", 2, P, "", "Yay!", {'when': 'Green Man beaten'}),
 ("B2-space", "basic", 2, P, "", "Yay!", {'when': 'Fenrir beaten'}),
 ("B3", "basic", 2, Q, "", "", {'when': 'Lost to the boss (Oh no!)'}),
 ("B4", "later", 3, Q, "", "", {'when': 'Boss moments: new pegs, combo, big gem bucket'}),
 ("H1", "basic", 3, Q, "", "", {'when': 'Wrong stone: the sink (never the answer yet)'}),
 ("H2", "later", 2, Q, "", "", {'when': 'Lead-in before she says the right number'}),
 ("H3", "basic", 1, Q, "", "", {'when': "The 'then' in a count-on after a miss", 'alias': 'count_then'}),
 ("H4", "basic", 1, Q, "", "", {'when': "The 'then' counting back on the red die", 'alias': 'count_back_then'}),
 ("H5", "later", 1, Q, "", "", {'when': 'Hidden die help after a miss'}),
 ("H6", "later", 2, Q, "", "", {'when': 'Two misses in a row on one guess'}),
 ("H7", "later", 1, Q, "", "", {'when': 'She stops counting pips (two monsters beaten)', 'alias': 'count_quiet'}),
 ("R1", "basic", 2, Q, "", "", {'when': 'Heart stone reached, a heart comes back'}),
 ("R2", "later", 2, Q, "", "", {'when': 'Down to the last heart'}),
 ("R3", "basic", 3, Q, "", "", {'when': 'All hearts gone, hero back at the start'}),
 ("L1", "basic", 2, P, "", "", {'when': 'Map opens after a boss win: next world opens'}),
 ("L2", "later", 2, Q, "", "", {'when': 'First clear of a world at this Level'}),
 ("L3", "basic", 1, P, "", "Yay!", {'when': 'First completion of all five worlds in a level, including Level 10.'}),
 ("L4", "later", 10, Q, "", "", {'when': 'Level completion after L3, one take per level', 'order': True}),
 ("L5", "later", 2, Q, "", "", {'when': 'A world replayed that is already beaten (the map after its boss)'}),
 ("S1", "basic", 3, P, "", "Yay!", {'when': 'The child bought a shop item.'}),
 ("S2", "basic", 2, T, "Not enough yet.", "", {'when': 'Tapped a grey Buy: not enough yet'}),
 ("S3", "later", 2, Q, "", "", {'when': 'The child equipped a shop item.'}),
 ("N12", "basic", 1, Q, "Each die has the same number of dots. How many dots altogether?", "", {'when': 'Matching dice in Level 6 or the introduction to multiplication', 'once': True}),
 ("N13", "basic", 1, Q, "Times means equal groups. How many dots are there altogether?", "", {'when': 'Multiplication with two factors', 'once': True}),
 ("N14", "basic", 1, Q, "The groups are equal. How many dots go in each one?", "", {'when': 'Find the missing factor', 'once': True}),
 ("N15", "basic", 1, Q, "Share the dots equally. How many go in each group?", "", {'when': 'Divide a total into equal groups', 'once': True}),
 ("N16", "basic", 1, Q, "Add the dice that aren’t red. Then take away the red dots.", "", {'when': 'A mix of addition and subtraction. Some levels use plain dice, others green.', 'once': True}),
 ("N17", "basic", 1, Q, "Start at the number. Count on one for each dot.", "", {'when': 'Count on from the first numeral', 'once': True}),
 ("N18", "basic", 1, Q, "Start at the number. Count back one for each red dot.", "", {'when': 'Start at a numeral and count backwards for the red dots.', 'once': True}),
 ("N19", "basic", 1, Q, "Read the numbers. Tap the dots and I’ll count with you!", "", {'when': 'Level 5 numerals with visible dots', 'once': True}),
 ("N20", "basic", 1, Q, "Start at the number. Count on to add, then count back for the red die.", "", {'when': 'Count on and then back from a numeral', 'once': True}),
 ("R4", "basic", 1, Q, "Checkpoint! If you run out of hearts, you’ll come back here.", "", {'when': 'A flag appears on the progress bar after beating the miniboss. Hearts are unchanged.'}),
 ("R5", "basic", 1, Q, "Back at the flag with three hearts. Let’s go!", "", {'when': 'All hearts lost after the flag. The child resumes there with three hearts.'}),
]
cues = []
for cid, need, versions, fb, say, bubble, extra in rows:
    c = {"id": cid, "when": extra["when"], "need": need, "versions": versions,
         "fallback": fb, "say": say, "bubble": bubble}
    for k in ("order", "once", "alias"):
        if k in extra:
            c[k] = extra[k]
    cues.append(c)
out = {
  "version": 1,
  "_note": "Every place Ellwynn speaks, by the lines sheet's cue id. Made by tools/voice/make_cues.py; drop-in rules in docs/voice-drop-in.md.",
  "cues": cues,
}
root = os.path.join(os.path.dirname(__file__), "..", "..")
with open(os.path.join(root, "content", "ellwynn_cues.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(out, f, indent=1, ensure_ascii=False)
    f.write("\n")
print(len(cues), "cues")
