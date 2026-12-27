"""A stronger bow shot from PixelLab key poses (2026-12-27, Terrence: "some of
our bow animations are a bit weak, is there a way to clean them through you
and pixel lab iterations").

The old shot (tools/art/bow_draw.py) cut every pose out of PixelLab's first
eight bow frames, so the body never moved and the bow hardly bent. This one
asks PixelLab's edit-images-v2 for four real poses of each hero (about 10
generations each), then lines them up on the ready frame, puts them on the
hero's own colours and draws the string and the arrow over them.

  python3 tools/art/bow_keys.py key HERO POSE [--seed N]
      one key pose -> tools/art/bow_keys/HERO/POSE.png (+ .json)
  python3 tools/art/bow_keys.py build [HERO ...] [--sheet DIR]
      the attack frames -> art/heroes/clips/HERO/bow/ + content/hero_swings.json
      (--sheet writes a contact sheet with the marks and leaves the game alone)

Poses (each made from the ready frame, "pull" from the hero's "full"):
  nock   the back hand pinches the string beside the grip, bow still straight
  pull   the string half way back, bow a little bent
  full   the string at the cheek, bow bent hard
  loose  just let go: the back hand flies open behind, the bow kicks forward

tools/art/bow_keys.json, per hero, per pose:
  "hand": [x, y]     where the hand holds the string (the arrow's nock)
  "fist": [x, y, r]  hand pixels that stay in front of the arrow
  "tips": [[x, y], [x, y]]  where the string is tied (found from the bow if left out)
  "string": false    keep the string PixelLab drew and draw none
  "nudge": [dx, dy]  move the pose after it was lined up by the feet
  "ops": [...]       repairs, as in bow_draw.py (erase, paint, dot, near, copy)
All in the pixels of the game frame (the ready frame's grid, widened to "size").
"""
import json
import os
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import bow_draw as bd

ROOT = bd.ROOT
TOOLS = os.path.join(ROOT, "tools/art")
KEYS = os.path.join(TOOLS, "bow_keys")
TABLE = os.path.join(TOOLS, "bow_keys.json")
OUT = bd.OUT
FRAMES = ["ready", "lift", "nock", "pull", "full", "aim", "loose", "after", "settle"]
PLAY = {"fps": 16, "load": [0, 1, 1, 2],
        # nock, pull, full draw, hold and aim, let go, follow through, settle
        "order": [2, 2, 3, 3, 4, 4, 4, 5, 5, 5, 4, 4, 5, 5, 6, 6, 7, 7, 7, 8, 8], "release": 14}

NAMES = {
    "robodragon": "little robot dragon", "elf_mage": "young mage", "slime_knight": "slime knight in armour",
    "gryphon": "gryphon", "fawn": "fawn", "viking": "viking", "eagle": "eagle",
    "space_cat": "space cat in a space suit", "templar": "templar knight", "phoenix": "phoenix", "lion": "lion",
}
HAND = {"phoenix": "wing feathers", "templar": "gauntlet", "space_cat": "glove", "robodragon": "claw", "gryphon": "talon", "eagle": "wing feathers", "elf_mage": "hand", "viking": "hand",
        "slime_knight": "hand"}
POSES = {
    "nock": "NOCKING, before the draw: the front arm holds the wooden longbow out in front to the right, the back "
            "{hand} reaches all the way forward and just touches the bowstring right next to the bow grip, far from the "
            "face; the string is still straight and NOT pulled, the bow is not bent, feet planted wide, focused eyes, "
            "no arrow",
    "full": "at FULL DRAW: the front arm holds the wooden longbow straight out in front to the right, the back {hand} "
            "pulls the bowstring all the way back to the cheek, elbow raised high, the bow limbs strongly curved back, "
            "body leaning back a little, feet planted wide, focused eyes, no arrow",
    "pull": "at HALF DRAW: the back {hand} holds the bowstring only halfway back, in front of the chest, about halfway "
            "between the bow and the cheek, the bow only a little bent, everything else the same",
    "loose": "JUST AFTER RELEASING an arrow: the front arm still holds the wooden longbow out in front to the right, the "
             "bow kicks forward and tilts a little, the back {hand} has let go of the string and flies open backward "
             "behind the head, body rocking back, determined smile, no arrow",
}
TAIL = ", same character, same colours and markings, side view facing right"


def key(hero, pose, seed=0):
    d = os.path.join(KEYS, hero)
    os.makedirs(d, exist_ok=True)
    ready = os.path.join(d, "ready.png")
    if not os.path.exists(ready):
        shutil.copy(os.path.join(OUT, hero, "bow", "attack_00.png"), ready)
    src, pad = (os.path.join(d, "full.png"), 0) if pose == "pull" else (ready, 20)
    name = NAMES.get(hero, hero.replace("_", " "))
    desc = f"the same {name} archer " + POSES[pose].format(hand=HAND.get(hero, "paw")) + TAIL
    cmd = [sys.executable, os.path.join(TOOLS, "pl_edit.py"), src, os.path.join(d, pose + ".png"), desc, "--pad", str(pad)]
    if seed:
        cmd += ["--seed", str(seed)]
    subprocess.run(cmd, check=True)


HIT = ("flinching backwards: the hero is startled, leans back and stumbles back half a step, eyes squeezed shut, mouth "
       "open, then straightens up again into the ready stance; the bow stays a curved wooden longbow with its thin "
       "string, held upright in the front hand the whole time, it never straightens, never drops low and never turns "
       "into a stick; same number of arms and legs in every frame, same character, side view facing right, only the "
       "hero moves, plain empty background, no impact burst, no stars, no glow or flash effects")


def hit(hero, seed=0):
    """The hit reaction again, from the ready frame, with the bow kept upright
    (the first takes let the bow fall flat into a stick)."""
    d = os.path.join(KEYS, hero)
    out = os.path.join(d, "hit")
    cmd = [sys.executable, os.path.join(TOOLS, "pl_anim.py"), os.path.join(d, "ready.png"), out, HIT, "--frames", "8", "--loop"]
    if seed:
        cmd += ["--seed", str(seed)]
    subprocess.run(cmd, check=True)


def hit_frames(hero, room=44, wide=False):
    """The new hit takes on the ready frame's grid and colours, with `room` px
    more above and to the left (the bow goes up when the hero flinches).
    Returns (frames, left, top): how far the grid grew."""
    d = os.path.join(KEYS, hero)
    c = json.load(open(os.path.join(d, "hit-canvas.json")))
    ready = Image.open(os.path.join(d, "ready.png")).convert("RGBA")
    pal = palette(hero)
    frames = []
    for i in range(8):
        f = Image.open(os.path.join(d, "hit-%02d.png" % i)).convert("RGBA")
        L, T = min(room, c["ox"]), min(room, c["oy"])
        f = f.crop((c["ox"] - L, c["oy"] - T, c["ox"] + ready.width, c["oy"] + ready.height))
        a = snap(np.array(f), pal)
        lab, n = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
        sl = ndimage.find_objects(lab)
        size = ndimage.sum(a[..., 3] > 0, lab, range(1, n + 1))
        big = 1 + int(np.argmax(size))
        # bits of string PixelLab left floating: thin lines and specks off the hero
        drop = [k + 1 for k, s_ in enumerate(sl) if k + 1 != big and
                (size[k] < 40 or min(s_[0].stop - s_[0].start, s_[1].stop - s_[1].start) <= 2)]
        a[np.isin(lab, drop)] = 0
        if wide and i:
            # white flashes PixelLab drew along and above the bow
            bx = bow_tips(np.array(ready))[0][0] + L - 12
            ry = np.nonzero(np.array(ready)[..., 3].any(axis=1))[0][0] + T
            white = (a[..., 3] > 0) & (a[..., :3].min(-1) >= 245)
            yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
            a[white & ((xx >= bx) | (yy < ry))] = 0
            a = np.array(bd.tidy(Image.fromarray(a)))
        im = Image.fromarray(a)
        if i:
            # PixelLab's string comes and goes and pokes past the bow: draw one
            tips = bow_tips(a)
            im = bd.string(unstring(im, tips, wide), tips)
            # specks that hung on PixelLab's string until it came off
            b = np.array(im)
            lab, n = ndimage.label(b[..., 3] > 0, np.ones((3, 3)))
            if n > 1:
                size = ndimage.sum(b[..., 3] > 0, lab, range(1, n + 1))
                big = 1 + int(np.argmax(size))
                cx = ndimage.center_of_mass(b[..., 3] > 0, lab, range(1, n + 1))
                far = min(t[0] for t in tips) - 15  # motion lines left of the bow
                b[np.isin(lab, [k + 1 for k, s_ in enumerate(size) if k + 1 != big and
                                (s_ < 40 or (s_ < 120 and cx[k][1] < far))])] = 0
                im = Image.fromarray(b)
        frames.append(bd.tidy(im))
    # trim the extra room nobody used
    alpha = np.any([np.array(f)[..., 3] > 0 for f in frames], axis=0)
    ys, xs = np.nonzero(alpha)
    top, left = max(0, min(T, T - ys.min())), max(0, min(L, L - xs.min()))
    frames = [f.crop((L - left, T - top, f.width, f.height)) for f in frames]
    first = Image.new("RGBA", frames[0].size)
    first.paste(ready, (left, top))
    frames[0] = first
    return frames, left, top


def grow(im, left, top):
    if not (left or top):
        return im
    out = Image.new("RGBA", (im.width + left, im.height + top))
    out.paste(im, (left, top))
    return out


def offset(hero, pose):
    """Where the key's canvas starts on the ready frame's grid, before lining up."""
    j = json.load(open(os.path.join(KEYS, hero, pose + ".json")))
    dx, dy = -j["ox"], -j["oy"]
    if pose == "pull":
        fx, fy = offset(hero, "full")
        dx, dy = dx + fx, dy + fy
    return dx, dy


def feet(a):
    """The lowest quarter of the hero (legs and feet): what should not move."""
    on = a[..., 3] > 127
    rows = np.nonzero(on.any(axis=1))[0]
    top, bottom = rows[0], rows[-1]
    m = on.copy()
    m[: bottom - (bottom - top) // 4] = False
    return m


def line_up(ready, im, guess):
    """Move im (a key canvas) onto the ready frame's grid so the legs match."""
    want = feet(ready)
    best = (-1, guess)
    W, H = ready.shape[1], ready.shape[0]
    for dy in range(-10, 11):
        for dx in range(-12, 13):
            ox, oy = guess[0] + dx, guess[1] + dy
            c = Image.new("RGBA", (W, H))
            c.paste(im, (ox, oy))
            got = feet(np.array(c))
            score = (want & got).sum() / max(1, (want | got).sum())
            if score > best[0]:
                best = (score, (ox, oy))
    return best[1], best[0]


def palette(hero):
    # the ready frame, the hero's own sprite and the bow: not the clip's other
    # frames, which this script writes itself
    import hero_clips
    paths = [os.path.join(KEYS, hero, "ready.png"), hero_clips.hero_art(hero), os.path.join(ROOT, "art/weapons/bow.png")]
    cols = set()
    for p in paths:
        a = np.array(Image.open(p).convert("RGBA"))
        cols |= {tuple(int(v) for v in c) for c in a[a[..., 3] > 127][:, :3]}
    cols |= {bd.STRING[:3], bd.STRING_DARK[:3]}
    return np.array(sorted(cols), dtype=np.int32)


def snap(a, pal):
    a = a.copy()
    on = a[..., 3] > 127
    px = a[on][:, :3].astype(np.int32)
    d = ((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    a[on, :3] = pal[d.argmin(1)].astype(np.uint8)
    a[..., 3] = np.where(on, 255, 0)
    # keep the hero and the pieces near it (a bow limb can be cut off by the string)
    lab, n = ndimage.label(on, np.ones((3, 3), bool))
    if n > 1:
        size = ndimage.sum(on, lab, range(1, n + 1))
        a[np.isin(lab, [i + 1 for i, s in enumerate(size) if s < 8])] = 0
    return a


def bow_tips(a):
    """Top and bottom of the bow: the tallest run of pixels at the right of the hero."""
    # the wood, not a pale string or flash
    on = (a[..., 3] > 0) & ~((a[..., :3].min(-1) > 200) & ((a[..., :3].max(-1).astype(int) - a[..., :3].min(-1)) < 70))
    cols = np.nonzero(on.any(axis=0))[0]
    right = cols[-1]
    band = on[:, max(0, right - 26): right + 1]
    rows = np.nonzero(band.any(axis=1))[0]
    out = []
    for y in (rows[0] + 2, rows[-1] - 2):
        xs = np.nonzero(band[y])[0]
        if not len(xs):
            y = rows[0] if y < rows[len(rows) // 2] else rows[-1]
            xs = np.nonzero(band[y])[0]
        out.append([int(max(0, right - 26) + xs[len(xs) // 2]), int(y)])
    return out


_keys = {}


def pose_image(hero, spec, name, size):
    if (hero, name) in _keys:
        return _keys[hero, name]
    ready = np.array(Image.open(os.path.join(KEYS, hero, "ready.png")).convert("RGBA"))
    W = max(size, ready.shape[1])
    wide = np.zeros((ready.shape[0], W, 4), np.uint8)
    wide[:, : ready.shape[1]] = ready
    if name == "ready":
        im = Image.fromarray(wide)
        _keys[hero, name] = (im, None)
        return _keys[hero, name]
    raw = Image.open(os.path.join(KEYS, hero, name + ".png")).convert("RGBA")
    (ox, oy), score = line_up(wide, raw, offset(hero, name))
    p = spec.get(name, {})
    nx, ny = p.get("nudge", [0, 0])
    c = Image.new("RGBA", (W, wide.shape[0]))
    c.paste(raw, (ox + nx, oy + ny))
    a = snap(np.array(c), palette(hero))
    im = Image.fromarray(a)
    if p.get("ops"):
        im = bd.apply(hero, {"clean": [], "size": W}, im, p["ops"])
    _keys[hero, name] = (im, score)
    return _keys[hero, name]


def unstring(im, tips, wide=False):
    """Take a thin pale line (PixelLab's own string) off the strip between the bow's tips."""
    a = np.array(im)
    light = (a[..., 3] > 0) & (a[..., :3].min(-1) > 165) & ((a[..., :3].max(-1).astype(int) - a[..., :3].min(-1)) < 70)
    near = ndimage.convolve(light.astype(int), np.ones((3, 3), int), mode="constant")
    thin = light & (near <= 4)
    if wide:
        # flashes PixelLab drew along the bow: every pale pixel near it goes
        thin = light
    x0 = min(t[0] for t in tips) - 7
    x1 = max(t[0] for t in tips) + 3
    top, bottom = (0, a.shape[0]) if wide else (tips[0][1] - 2, tips[1][1] + 3)
    out = a.copy()
    for y, x in zip(*np.nonzero(thin)):
        if not (x0 <= x <= x1 and top <= y <= bottom):
            continue
        side = [a[y, x + d] for d in (-1, 1, -2, 2) if 0 <= x + d < a.shape[1] and not light[y, x + d]]
        solid = [c for c in side if c[3]]
        out[y, x] = solid[0] if len(solid) >= 2 or (solid and len(side) < 2) else 0
    return Image.fromarray(out)


def dress(im, p, slack=0, arrow=True):
    """String and arrow over a pose."""
    a = np.array(im)
    tips = p.get("tips") or bow_tips(a)
    hand = p.get("hand")
    bare = im.copy()
    if p.get("string", True):
        if hand:
            pts = [tips[0], hand, tips[1]]
        elif slack:
            pts = [tips[0], [(tips[0][0] + tips[1][0]) // 2 + slack, (tips[0][1] + tips[1][1]) // 2], tips[1]]
        else:
            pts = tips
        im = bd.string(im, pts)
    if hand and arrow:
        im.alpha_composite(bd.ARROW, (hand[0] - 1, hand[1] - bd.ARROW.height // 2))
    if hand and p.get("fist"):
        x, y, r = p["fist"]
        yy, xx = np.mgrid[0:im.height, 0:im.width]
        m = (xx - x) ** 2 + (yy - y) ** 2 <= r * r + 1
        a, b = np.array(im), np.array(bare)
        m &= b[..., 3] > 0
        a[m] = b[m]
        im = Image.fromarray(a)
    return im, tips


def build_hero(hero, spec):
    size = spec.get("size", 0)
    out, marks = [], []
    for name in FRAMES:
        src = {"lift": "nock", "aim": "full", "after": "loose", "settle": "ready"}.get(name, name)
        im, score = pose_image(hero, spec, src, size)
        im = im.copy()
        p = dict(spec.get(src, {}))
        if name == "aim":
            # lean into the aim: the whole hero a pixel back
            moved = Image.new("RGBA", im.size)
            moved.paste(im, (-1, 0))
            im = moved
            p = {**p, **{k: [v[0] - 1, v[1]] + v[2:] for k, v in p.items() if k in ("hand", "fist")}}
            if p.get("tips"):
                p["tips"] = [[x - 1, y] for x, y in p["tips"]]
        if name == "ready":
            out.append(im)
            marks.append((None, None))
            continue
        if name == "lift":
            p["hand"] = None
        if name in ("loose", "after"):
            # PixelLab's own string after the shot is often broken: draw it whole
            p["string"] = True
            im = unstring(im, p.get("tips") or bow_tips(np.array(im)))
        slack = 0
        im, tips = dress(bd.tidy(im), p, slack=slack)
        out.append(im)
        marks.append((tips, p.get("hand"), score))
    return out, marks


def shot(spec):
    hand = spec["full"]["hand"]
    return [hand[0] - 1 + bd.ARROW.width // 2, hand[1]]


def sheet(hero, ims, marks, d):
    z = 3
    W, H = ims[0].size
    s = Image.new("RGBA", (W * z * 5, H * z * 2), (74, 58, 82, 255))
    dr = ImageDraw.Draw(s)
    for i, im in enumerate(ims):
        x0, y0 = i % 5 * W * z, i // 5 * H * z
        s.alpha_composite(im.resize((W * z, H * z), Image.NEAREST), (x0, y0))
        dr.text((x0 + 4, y0 + 4), FRAMES[i] + ("" if marks[i][0] is None else " %.2f" % (marks[i][2] or 0)), fill=(255, 255, 0))
        for g in range(0, W, 10):
            dr.line([(x0 + g * z, y0 + H * z - 6), (x0 + g * z, y0 + H * z)], fill=(255, 255, 255))
        for g in range(0, H, 10):
            dr.line([(x0, y0 + g * z), (x0 + 6, y0 + g * z)], fill=(255, 255, 255))
    s.save(os.path.join(d, hero + "-bowkeys.png"))


def main():
    argv = sys.argv[1:]
    if not argv:
        raise SystemExit(__doc__)
    if argv[0] == "hit":
        seed = int(argv[argv.index("--seed") + 1]) if "--seed" in argv else 0
        hit(argv[1], seed)
        return
    if argv[0] == "key":
        seed = int(argv[argv.index("--seed") + 1]) if "--seed" in argv else 0
        key(argv[1], argv[2], seed)
        return
    out_dir = argv[argv.index("--sheet") + 1] if "--sheet" in argv else ""
    if out_dir:
        i = argv.index("--sheet")
        del argv[i:i + 2]
    table = json.load(open(TABLE))
    swings = json.load(open(bd.SWINGS))
    for hero in argv[1:] or [h for h in table if h[0] != "_"]:
        spec = table[hero]
        ims, marks = build_hero(hero, spec)
        if out_dir:
            sheet(hero, ims, marks, out_dir)
            print(hero, "sheet")
            continue
        d = os.path.join(OUT, hero, "bow")
        entry = swings["swings"][hero]["bow"]
        # the anchor as it is on the ready frame's own grid (kept, so a rebuild is the same)
        base = entry.setdefault("ready_anchor", entry["anchor"])
        left = top = 0
        if os.path.exists(os.path.join(KEYS, hero, "hit-canvas.json")):
            hits, left, top = hit_frames(hero, wide=spec.get("hit_wide", False))
            for i, im in enumerate(hits):
                im.save(os.path.join(d, "hit_%02d.png" % i))
        for f in os.listdir(d):
            if f.startswith("attack_"):
                os.remove(os.path.join(d, f))
        for i, im in enumerate(ims):
            grow(bd.tidy(im), left, top).save(os.path.join(d, "attack_%02d.png" % i))
        sx, sy = shot(spec)
        left, top = int(left), int(top)
        entry["anchor"] = [base[0] + left, base[1] + top]
        entry["attack"] = {"frames": len(ims), "fps": PLAY["fps"], "order": PLAY["order"],
                           "release": PLAY["release"], "load": PLAY["load"], "shot": [sx + left, sy + top]}
        print(hero, "bow:", len(ims), "frames")
    if not out_dir:
        json.dump(swings, open(bd.SWINGS, "w"), indent=1)


if __name__ == "__main__":
    main()
