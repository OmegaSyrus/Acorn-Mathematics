"""Build a portable, offline listening and script review from the game's cues."""
import argparse
import base64
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOICE = ROOT / "audio/voice"
HERE = Path(__file__).resolve().parent

# The sheet's 'say' is device fallback text. Prefer the words in the recordings.
# A pipe separates alternative takes, except on L4 and the old ordered T14.
SCRIPT = {
    "K1": "Ooh, who's playing today?",
    "K2": "Hi there!|There you are!|Hello, adventurer!",
    "K3": "Pick a picture!",
    "K4": "Ask a grown-up to type your name.",
    "K5": "Nice to meet you!|We're a team now!",
    "M1": "Hi, I'm Ellwynn! We need you to defeat some scary monsters and get some gems! Tap Play to begin your journey, or Shop to spend your gems! Good luck!",
    "M2": "Welcome back!|Ready for another adventure?|Ooh, it's you!",
    "M3": "Let's go!|Off we go!|Adventure time!",
    "M5": "Let's see what's in the shop!|Time to spend some gems!",
    "M6": "Ready to play?|Back to our adventure!",
    "M7": "Level picked!",
    "T1": "Let's get across!",
    "T2": "Tap Roll!",
    "T3": "Count the dots. Tap each dot to count it.",
    "T4": "Find the stone with that number, and tap it.",
    "T5": "Now tap Go!",
    "T6": "That's it! You made the jump!",
    "T7": "Oh no! That stone sank! You lost a heart. Lose them all, and you start again!",
    "T8": "Gems! You can spend them in the shop!",
    "T9": "A monster! It swings dice at you! Pick the shield with that number to block!",
    "T10": "Your turn! Hit back!",
    "T11": "Ooh! A heart stone gives you a heart back.",
    "T12": "Tap the door!",
    "T13": "Whoa! A big monster! Block it, just like before!",
    "T15": "Let's count!",
    "P1": "Pick a world!",
    "P2": "It's locked! Beat the one before it first!",
    "P3": "Roll!|Roll the dice!",
    "P4": "Which stone is safe?|Ooh, which stone is safe?",
    "P5": "Roll again!",
    "P6": "Go, go, go!",
    "P7": "Block!|Block it!",
    "P8": "Shield bash!|Bash it!",
    "P9": "Tap the door!",
    "P10": "Try again! You can do it!",
    "P13": "Tap a picture, then tap Buy.",
    "W1": "Watch out for the lava!|Into the Lava Caves!",
    "W2": "Look at those crystals!|Welcome to the Crystal Mines!",
    "W3": "Ooh, a squishy bog!|Let's hop across the bog!",
    "W4": "Look at those mushrooms!|Into the Mushroom Forest!",
    "W5": "We're in space!|Let's hop across the stars!",
    "W6": "All warmed up!|Ready for the next challenge?",
    "N1": "Two dice! Add them up!",
    "N2": "Here come some bigger numbers!",
    "N3": "Ooh, the red die takes away!",
    "N4": "Three dice!",
    "N5": "The stones show their place.",
    "N6": "Use the numbers to find your way!",
    "N7": "Four dice! Take your time.",
    "N8": "One die is hiding! Find the missing number!",
    "N9": "Look for the hidden die. Which number is missing?",
    "N10": "Let's count back past ten!",
    "N11": "Check the signs carefully!",
    "C3": "You got it!|That's right!|Nice work!|Woo-hoo!",
    "C5": "Gems!|Treasure!|Ooh, shiny!|Look what you found!",
    "C6": "We made it!|Safe and sound!",
    "C7": "A star! You kept all your hearts!|A perfect crossing!",
    "F1": "A monster!|Here comes trouble!|Get ready!",
    "F3": "Blocked!|Great block!|Nice save!",
    "F4": "Ouch!|Oh, a heart!",
    "F5": "You beat it!|Hooray!|We did it!|What a win!",
    "F6": "Let’s give it another go!|We’ll get it next time!",
    "F7": "Eeek! That chest has teeth!",
    "D1": "It's the Surtling Chief!",
    "D2": "The Lantern Lord! Look at his dice!",
    "D3": "Two foes! They take turns!",
    "D4": "Count on! Start from the number, then count the dots.",
    "D5": "Read it! Tap a number to see the dots.",
    "D6": "You won! Through the door!|Ready for the boss?",
    "D7": "Let's try again!|One more go?",
    "D8": "Just one left!|One down, one to go!",
    "B1-lava": "The Skeleton Dragon! Watch out!",
    "B1-crystal": "It's the Knocker King!",
    "B1-bog": "Look out! Jenny Greenteeth!",
    "B1-mushroom": "Here comes the Green Man!",
    "B1-space": "It's Fenrir! What big teeth!",
    "B2-lava": "You beat the Skeleton Dragon!|That dragon's all rattled!",
    "B2-crystal": "You beat the Knocker King!|The mines are safe again!",
    "B2-bog": "You beat Jenny Greenteeth!|We made it past Jenny!",
    "B2-mushroom": "You beat the Green Man!|The forest is safe!",
    "B2-space": "You beat Fenrir!|We did it, all the way through space!",
    "B3": "Oh no!|That was a tough one!",
    "B4": "What a haul!|Look at all those gems!|A bucket full of treasure!",
    "H1": "Oh! It sank!|Splash!|Whoops!",
    "H2": "The answer is…|Let's see…",
    "H3": "Then…",
    "H4": "Count back…",
    "H5": "Which number makes it work?",
    "H6": "Take your time.|Let's look again.",
    "H7": "Your turn to count!",
    "R1": "A heart back!|Feeling better?",
    "R2": "One heart left!|Last heart. Take your time.",
    "R3": "Let's start again!|Back to the start!|Ready to try again?",
    "L1": "A new world!|Look where we can go now!",
    "L2": "World complete!|You cleared this world!",
    "L3": "Yay! You did it!",
    "L4": "Level one complete! Here comes Leo!|Ooh! Sir Tam is ready to play!|Wow! You found Blaze!|Woohoo! Black Bolt is yours!|Yay! You unlocked Plum Bolt!|You beat level six! Pink Bolt is ready!|Level seven complete! You can multiply equal groups!|Level eight complete! You found the missing factors!|Level nine complete! You shared the dots equally!|You cleared level ten! All five worlds. What an adventure!",
    "L5": "You did it again!|Another win!",
    "S1": "It's yours!|Great choice!|Ooh, I like it!",
    "S2": "Not enough yet.|Ooh, you need more for that one!",
    "S3": "All set!|Looking good!",
}

# Retain engine IDs for old content and tests, but omit them from the
# current recording list, including the old post-duel door recording.
INACTIVE = {"T14", "P9", "P11", "P12", "D6", "N10", "N11", "H2", "H5", "H6", "F7"}
CONTEXT = {
    "K2": "An existing player taps their profile on the player selection screen.",
    "K3": "The picture choices appear during child setup or an avatar change. Ellwynn invites the child to choose. Tapping a picture plays a tone.",
    "K4": "During child setup, tapping Next after choosing a picture opens the name screen.",
    "N1": "2 + 3 = ? Only two visible addends. Never used for a red die or multiplication.",
    "N3": "6 − 2 = ? Count back two from six. The red die tells how many to take away.",
    "N4": "Three dice appear. The signs can vary.",
    "N5": "In Space, the stepping stones are stars. The current recording says “stones”.",
    "H7": "After two monsters, the child counts the dots independently. Levels 4 and 5 keep spoken counting throughout.",
    "R3": "The child runs out of hearts before the miniboss checkpoint and returns to the start.",
    "T3": "The first visible dot-counting roll without subtraction, a hidden die or a starting numeral.",
    "P4": "Generic landing prompt. Each world uses its own word when that recording is available.",
    "N6": "The numbered guide along the crossing. Keep the wording independent of the spacing.",
    "N7": "Four dice appear. Some rolls include a red die.",
    "N12": "Levels 6 and 7 · Matching dice. Example roll of 4 + 4 + 4.",
    "N13": "Level 7 onward · 3 × 4 = ? Find the total in three equal groups.",
    "N14": "Level 8 and the Level 9 warm-up · 5 × ? = 15. Find how many are in each group.",
    "N15": "Levels 9 and 10 · 12 ÷ 3 = ? Share twelve dots among three groups.",
    "N16": "Mixed signs · 2 + 3 − 2 = ? Add the first two dice, then subtract the red die.",
    "N17": "Level 4 · The child starts at 5. Tapping two dots plays “six” and “seven” as separate number clips.",
    "N18": "Level 4 · The child starts at 5. Tapping two red dots plays “four” and “three” as separate number clips.",
    "N19": "Level 5 · Numbers and countable dots stay visible throughout, even after the flag.",
    "N20": "Level 4 · 5 + 3 − 2 = ? Start at five, count on three, then back two.",
    "H3": "After a miss, between the starting number and the next number while adding.",
    "H4": "After a miss, at the switch to subtraction. Six … five, four. Stops at zero.",
    "B4": "A big bucket of gems after beating a boss.",
    "M1": "The introduction plays on the first menu visit and when the child taps Ellwynn. It uses one recording.",
}
SUGGEST = {
    "T7": "Oh! That stone sank. You lost a heart. Keep going!",
    "D5": "Tap a numbered die to see its dots.",
    "M1": "Hi, I'm Ellwynn! Tap Play to start an adventure, or Shop to spend your gems. Tap me to hear this again.",
    "T9": "A monster! Pick the shield with the right answer to block!",
    "T4": "Find the right answer and tap it!",
}
SECTIONS = {
    "K": "Player profiles", "M": "Main menu", "T": "Tutorials", "P": "Prompts",
    "W": "Worlds", "N": "Math", "C": "Cheers", "F": "Fights", "D": "Minibosses",
    "B": "Bosses", "H": "Hints", "R": "Hearts", "L": "Level rewards", "S": "Shop",
}
PRIORITY = ["N17", "N18", "N20", "N19", "N8", "N9", "N12", "N13",
            "N14", "N15", "R4", "R5", "T7", "N3", "N1", "N16", "H3", "H4", "T3", "T4", "T9"]
WORDS = ("zero one two three four five six seven eight nine ten eleven twelve thirteen "
         "fourteen fifteen sixteen seventeen eighteen nineteen twenty twenty-one twenty-two "
         "twenty-three twenty-four").split()


def review():
    rows = []
    clips = {}

    def add(key, group, when, text, *, note="", current="", file=None, target=None):
        destination = target or VOICE / "lines" / (key + ".mp3")
        source = file or destination
        src = ""
        if source.exists():
            src = source.relative_to(ROOT).as_posix()
            clips[src] = base64.b64encode(source.read_bytes()).decode("ascii")
        rows.append(dict(id=key, group=group, when=when, text=text, current=current,
                         note=note, src=src, target=destination.relative_to(ROOT).as_posix()))

    catalog = json.loads((ROOT / "content/ellwynn_cues.json").read_text(encoding="utf-8"))
    for cue in catalog["cues"]:
        key = cue["id"]
        if key in INACTIVE:
            continue
        takes = SCRIPT.get(key, cue.get("say", "")).split("|")
        if not all(takes) or (key != "M1" and len(takes) != cue["versions"]):
            raise ValueError(f"Check draft coverage for {key}")
        group = "Math first" if key in PRIORITY else SECTIONS[key[0]]
        note = ""
        if key in SUGGEST:
            note = "Proposed replacement · Listen to the original below"
        elif key in ("D9", "D10", "R4", "R5") or (key.startswith("N") and int(key[1:]) >= 12):
            note = "New in the ten-level game · Awaiting recording"
        for i, words in enumerate(takes, 1):
            suffix = f"_{i}" if i > 1 else ""
            when = CONTEXT.get(key, cue["when"])
            if key == "M3" and i == 1:
                when += " · Dedicated Play line. The general “Let’s go!” cheer is a separate file."
            if key == "C3" and i == 4:
                when += " · Dedicated correct-answer cheer. The general “Woo-hoo!” cheer is a separate file."
            if key == "L4":
                when = f"Level {i} complete · " + ("New hero and topper" if i <= 6 else "Five trophies and a celebration")
            elif len(takes) > 1:
                when += f" · Take {i} of {len(takes)}"
            add(key + suffix, group, when, SUGGEST.get(key, words), note=note,
                current=words if key in SUGGEST else "")
            if key == "P4":
                for noun, world in zip(("rock", "stalagmite", "tussock", "mushroom", "star"),
                                       ("Lava Caves", "Crystal Mines", "The Bog", "Mushroom Forest", "Space")):
                    add("P4-" + noun + suffix, group, f"{world} · Pick a safe landing · Take {i}",
                        words.replace("stone", noun))
    for n, word in enumerate(WORDS):
        a = VOICE / "lines" / f"A{n}.mp3"
        add(f"A{n}", "Answer numbers", "Cheerful answer · Spoken on its own", word.capitalize() + "!",
            file=a if a.exists() else VOICE / "ellwynn" / f"answer-{n}.mp3")
        add(f"Q{n}", "Counting numbers", f"Short, level counting voice · Currently uses A{n}", word.capitalize() + ".")
    for key, words in [("yay", "Yay!"), ("woohoo", "Woo-hoo!"), ("letsgo", "Let's go!")]:
        name = "placeholder-" + key
        add(name, "Stand-ins", "Fallback cheer when a dedicated line is missing. This recording can serve several game events.", words,
            target=VOICE / "ellwynn" / (name + ".mp3"))
    # The original P9 file ("Tap the door!") belongs to the removed
    # post-miniboss door. T12 is the current crossing door.
    if len({r["id"] for r in rows}) != len(rows):
        raise ValueError("Duplicate take")
    groups = ["Math first", *SECTIONS.values(), "Answer numbers", "Counting numbers", "Stand-ins"]
    rows.sort(key=lambda r: (groups.index(r["group"]), PRIORITY.index(r["id"]) if r["id"] in PRIORITY else len(PRIORITY)))
    return dict(rows=rows, clips=clips, voice="Bubbles", voiceId="cl7Lq9M5lHPrBM5kbtI6")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path, nargs="?", default=ROOT / ".godot/Ellwynn-ten-level-review.html")
    args = p.parse_args()
    data = review()
    template = (HERE / "review.template.html").read_text(encoding="utf-8")
    output = template.replace("/*REVIEW_DATA*/", json.dumps(data, ensure_ascii=False).replace("<", "\\u003c"))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(output, encoding="utf-8")
    print(f"{len(data['rows'])} takes, {len(data['clips'])} clips. {args.output}")


if __name__ == "__main__":
    main()
