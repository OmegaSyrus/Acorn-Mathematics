"""Build a portable, offline listening and script review from the game's cues."""
import argparse
import base64
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOICE = ROOT / "audio/voice"
HERE = Path(__file__).resolve().parent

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
SECTIONS = {
    "K": "Player profiles", "M": "Main menu", "T": "Tutorials", "P": "Prompts",
    "W": "Worlds", "N": "Math", "C": "Cheers", "F": "Fights", "D": "Minibosses",
    "B": "Bosses", "H": "Hints", "R": "Hearts", "L": "Level rewards", "S": "Shop",
}
PRIORITY = ["N17", "N18", "N20", "N19", "N8", "N9", "N12", "N13",
            "N14", "N15", "R4", "R5", "T7", "N3", "N1", "N16", "H3", "H4", "T3", "T4", "T9"]


def review():
    manifest = json.loads((HERE / "production.json").read_text(encoding="utf-8"))
    recordings = {r["id"]: r for r in manifest["recordings"]}
    if len(recordings) != len(manifest["recordings"]):
        raise ValueError("Duplicate recording ID")
    rows = []
    clips = {}

    def add(key, group, when, *, target=None):
        destination = target or VOICE / "lines" / (key + ".mp3")
        recording = recordings.pop(key)
        if destination.relative_to(ROOT).as_posix() != recording["target"]:
            raise ValueError(f"Unexpected recording path for {key}")
        source = destination
        src = ""
        if source.exists():
            src = source.relative_to(ROOT).as_posix()
            clips[src] = base64.b64encode(source.read_bytes()).decode("ascii")
        rows.append(dict(id=key, group=group, when=when, text=recording["text"],
                         current="", note="", direction=recording.get("direction", ""),
                         src=src, target=recording["target"]))

    catalog = json.loads((ROOT / "content/ellwynn_cues.json").read_text(encoding="utf-8"))
    for cue in catalog["cues"]:
        key = cue["id"]
        if key in INACTIVE:
            continue
        count = 1 if key == "M1" else cue["versions"]
        group = "Math first" if key in PRIORITY else SECTIONS[key[0]]
        for i in range(1, count + 1):
            suffix = f"_{i}" if i > 1 else ""
            when = CONTEXT.get(key, cue["when"])
            if key == "M3" and i == 1:
                when += " · Dedicated Play line. The general “Let’s go!” cheer is a separate file."
            if key == "C3" and i == 4:
                when += " · Dedicated correct-answer cheer. The general “Woo-hoo!” cheer is a separate file."
            if key == "L4":
                when = f"Level {i} complete · " + ("New hero and topper" if i <= 6 else "Five trophies and a celebration")
            elif count > 1:
                when += f" · Take {i} of {count}"
            add(key + suffix, group, when)
            if key == "P4":
                for noun, world in zip(("rock", "stalagmite", "tussock", "mushroom", "star"),
                                       ("Lava Caves", "Crystal Mines", "The Bog", "Mushroom Forest", "Space")):
                    add("P4-" + noun + suffix, group, f"{world} · Pick a safe landing · Take {i}")
    for n in range(25):
        add(f"A{n}", "Answer numbers", "Cheerful answer · Spoken on its own")
        add(f"Q{n}", "Counting numbers", "Plain count · Played when a dot lights up")
    for key in ("yay", "woohoo", "letsgo"):
        name = "placeholder-" + key
        add(name, "Stand-ins", "Fallback cheer when a dedicated line is missing.",
            target=VOICE / "ellwynn" / (name + ".mp3"))
    if recordings:
        raise ValueError(f"Unused recordings: {list(recordings)}")
    groups = ["Math first", *SECTIONS.values(), "Answer numbers", "Counting numbers", "Stand-ins"]
    rows.sort(key=lambda r: (groups.index(r["group"]), PRIORITY.index(r["id"]) if r["id"] in PRIORITY else len(PRIORITY)))
    return dict(rows=rows, clips=clips, voice=manifest["voice"], voiceId=manifest["voice_id"])


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path, nargs="?", default=ROOT / ".godot/Ellwynn-recorded-review.html")
    args = p.parse_args()
    data = review()
    template = (HERE / "review.template.html").read_text(encoding="utf-8")
    output = template.replace("/*REVIEW_DATA*/", json.dumps(data, ensure_ascii=False).replace("<", "\\u003c"))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(output, encoding="utf-8")
    print(f"{len(data['rows'])} takes, {len(data['clips'])} clips. {args.output}")


if __name__ == "__main__":
    main()
