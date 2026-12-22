"""The bow shot, drawn by hand from the clips' own frames (Terrence 2026-12-22:
"fix the bow draw frames so the character draws the bow then releases ... let
the shot play longer than the other animations").

  python3 tools/art/bow_draw.py [HERO ...] [--sheet DIR]

PixelLab's eight bow frames (kept in tools/art/bow_src/<hero>/0..7.png) lift an
arm and let the arrow go at once. This builds a longer clip out of them: the
hand goes to the string, pulls it back with an arrow on it, holds, and lets go.
The poses are cut from the hero's own frames; the string, the arrow and the
bend of the bow are drawn here, so they match from frame to frame.

bow_draw.json: {"_play": {...}, "hero": {"size": w, "clean": [n, ..], "poses": {name: pose}}}
size: how wide the frames get (room for the arrow); clean: the frames without
baked strings and arrows; "pre": {"n": ops} repairs frame n before it is used
pose: {"src": n, "ops": [...], "hand": [x, y], "fist": [x, y, r], "arrow": y,
       "bend": px, "bow": [x0, x1], "tips": [[x, y], [x, y]]}
  src    the frame it starts from; "like": another pose to start from instead
  ops    ["copy", n, [[x, y], ..], dx, dy]   that part of frame n, moved
         ["limb", n, [[x, y], ..], [a, b], [c, d]]   the limb in that part of
                                             frame n, lying from a to b, turned
                                             and stretched to go from c to d (one
                                             more item: turned over as well)
         ["erase", [[x, y], ..]]             clear a part
         ["paint", [[x, y], ..], [r, g, b]]  fill a part with one colour
         ["mend", [[x, y], ..], w, [n, ..]]  take a baked line (an old string or
                                             arrow, w wide) off the hero, with what
                                             the clean frames show at that spot
         ["near", [[x, y], ..], w, dx, dy]   paint a line over with the pixels
                                             dx, dy away from it
         ["dot", [[x, y], ..], [r, g, b]]    single pixels ([] clears them)
         ["shift", dx, dy]                   move the whole hero
  hand   where the hand holds the string; without it the string is straight
         (or bowed by "slack" px, just after the shot)
         ("hand": null undoes the one from "like")
  fist   the part of the hand that stays in front of the string and arrow
  arrow  how high the arrow lies; it runs from the hand past the bow
  bend   how far the bow's tips come back
  bow    the columns the bow is in (and no part of the hero above or below it)
  tips   where the string is tied, if it can't be found from "bow"
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "tools/art/bow_src")
OUT = os.path.join(ROOT, "art/heroes/clips")
SWINGS = os.path.join(ROOT, "content/hero_swings.json")
STRING, STRING_DARK = (232, 220, 192, 255), (112, 84, 62, 255)
ARROW = Image.open(os.path.join(ROOT, "art/weapons/arrow.png")).convert("RGBA").rotate(-90, expand=True)
ARROW = ARROW.crop(ARROW.getbbox()).transpose(Image.FLIP_LEFT_RIGHT)


def area(size, poly):
    m = Image.new("1", size)
    ImageDraw.Draw(m).polygon([tuple(p) for p in poly], fill=1, outline=1)
    return np.array(m)


def stroke(size, line, w):
    m = Image.new("1", size)
    ImageDraw.Draw(m).line([tuple(p) for p in line], fill=1, width=w)
    return np.array(m)


def mend(a, line, w, sources):
    """Take a baked line off the hero: a short piece at a time, look for the
    same spot in the clean frames (moved a little either way) and copy only
    the pixels under the line from there."""
    h, wide = a.shape[:2]
    whole = stroke((wide, h), line, w)
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        n = max(1, int(round(max(abs(x1 - x0), abs(y1 - y0)) / 8)))
        for k in range(n):
            p = [round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)]
            q = [round(x0 + (x1 - x0) * (k + 1) / n), round(y0 + (y1 - y0) * (k + 1) / n)]
            mask = stroke((wide, h), [p, q], w)
            m = 7
            l, r = max(0, min(p[0], q[0]) - m), min(wide, max(p[0], q[0]) + m + 1)
            t, d = max(0, min(p[1], q[1]) - m), min(h, max(p[1], q[1]) + m + 1)
            here = a[t:d, l:r].astype(int)
            look = ~whole[t:d, l:r]
            if look.sum() < 20:
                continue
            best = (1e9, None)
            for src in sources:
                pad = np.pad(src, ((16, 16), (16, 16), (0, 0))).astype(int)
                for dy in range(-8, 9):
                    for dx in range(-14, 15):
                        there = pad[t + 16 + dy:d + 16 + dy, l + 16 + dx:r + 16 + dx]
                        diff = np.abs(here[..., :3] - there[..., :3]).sum(axis=2)
                        diff[(here[..., 3] > 0) != (there[..., 3] > 0)] = 400
                        cost = np.minimum(diff, 400)[look].mean() + 0.3 * (abs(dx) + abs(dy))
                        if cost < best[0]:
                            best = (cost, there)
            piece = mask[t:d, l:r]
            a[t:d, l:r][piece] = best[1][piece].astype(np.uint8)


def limb(a, mask, was, now, turn=1):
    """A straight limb inside mask, lying along the line `was`, turned and
    stretched to lie along `now`; every pixel is one of the old ones."""
    p, q = np.array(was, float), np.array(now, float)
    u, v = p[1] - p[0], q[1] - q[0]
    un, vn = np.array([-u[1], u[0]]) / np.hypot(*u), np.array([-v[1], v[0]]) / np.hypot(*v)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    rx, ry = xx - q[0][0], yy - q[0][1]
    along = (rx * v[0] + ry * v[1]) / (v @ v)
    side = (rx * vn[0] + ry * vn[1]) * turn
    # past either end (the hand, the shoulder) nothing is stretched
    size = np.hypot(*u)
    past = np.where(along < 0, along * np.hypot(*v) / size, np.where(along > 1, 1 + (along - 1) * np.hypot(*v) / size, along))
    sx = np.rint(p[0][0] + past * u[0] + side * un[0]).astype(int)
    sy = np.rint(p[0][1] + past * u[1] + side * un[1]).astype(int)
    ok = (sx >= 0) & (sy >= 0) & (sx < a.shape[1]) & (sy < a.shape[0])
    out = np.zeros_like(a)
    sx, sy = np.clip(sx, 0, a.shape[1] - 1), np.clip(sy, 0, a.shape[0] - 1)
    ok &= mask[sy, sx] & (a[sy, sx, 3] > 0)
    out[ok] = a[sy, sx][ok]
    return out


def edge(a, part):
    """Close a moved limb with the hero's own dark outline where it now ends
    in the open."""
    solid = a[..., 3] > 0
    rim = solid & ~(np.roll(solid, 1, 0) & np.roll(solid, -1, 0) & np.roll(solid, 1, 1) & np.roll(solid, -1, 1))
    tones, n = np.unique(a[rim][:, :3], axis=0, return_counts=True)
    dark = tones[n.argmax()]
    lum = a[..., :3].astype(int).sum(axis=2)
    open_ = part & rim & (lum > int(dark.astype(int).sum()) + 90)
    a[open_] = (*dark, 255)


def find_tips(a, x0, x1):
    """Where the string is tied: just inside the top and bottom of the bow."""
    rows = np.nonzero(a[:, x0:x1 + 1, 3].any(axis=1))[0]
    rows = max(np.split(rows, np.nonzero(np.diff(rows) > 1)[0] + 1), key=len)
    out = []
    for y in (rows[0] + 3, rows[-1] - 3):
        out.append([x0 + int(np.nonzero(a[y, x0:x1 + 1, 3])[0][0]), int(y)])
    return out


def bow_runs(a, pose):
    """The bow's run of pixels in each row: {y: (x0, x1)}."""
    lo, hi = pose["bow"]
    top, bottom = pose["tips"][0][1] - 5, pose["tips"][1][1] + 5
    runs = {}
    for y in range(max(0, top), min(a.shape[0], bottom + 1)):
        xs = [x for x in range(lo, min(hi + 1, a.shape[1])) if a[y, x, 3]]
        if not xs:
            continue
        x1 = x0 = xs[-1]
        while x0 - 1 >= lo and a[y, x0 - 1, 3] and x1 - x0 < 9:
            x0 -= 1
        runs[y] = (x0, x1)
    return runs


def bend(a, pose, px):
    """Pull the bow's tips back, each row whole pixels, the grip staying put."""
    top, bottom = pose["tips"][0][1], pose["tips"][1][1]
    grip = pose.get("grip", (top + bottom) // 2)
    runs = bow_runs(a, pose)
    if px < 0:
        px, way = -px, -1
    else:
        way = 1
    lift = {}
    for y, (x0, x1) in runs.items():
        far = (grip - top) if y < grip else (bottom - grip)
        t = min(1.0, max(0.0, (abs(y - grip) - 9) / max(1.0, far - 9)))
        d = way * int(round(px * t ** 1.5))
        if d:
            lift[y] = (x0, x1, d, a[y, x0:x1 + 1].copy())
    for y, (x0, x1, d, _) in lift.items():
        # where the hero touches the bow, the bow leaves no slit behind
        touch = -d if d < 0 and x0 and a[y, x0 - 1, 3] else 0
        a[y, x0 + touch:x1 + 1] = 0
    for y, (x0, x1, d, run) in lift.items():
        at = a[y, x0 - d:x1 + 1 - d]
        at[run[:, 3] > 0] = run[run[:, 3] > 0]


def string(im, pts):
    m = Image.new("1", im.size)
    ImageDraw.Draw(m).line([tuple(p) for p in pts], fill=1, width=1)
    a = np.array(im)
    for y, x in zip(*np.nonzero(np.array(m))):
        c = a[y, x]
        light = c[3] and int(c[0]) * 3 + int(c[1]) * 6 + int(c[2]) > 2150
        a[y, x] = STRING_DARK if light else STRING
    return Image.fromarray(a)


_frames = {}


def frame(hero, n, spec):
    """Source frame n, widened, with its own "pre" repairs done."""
    if (hero, n) not in _frames:
        im = Image.open(os.path.join(SRC, hero, "%d.png" % n)).convert("RGBA")
        wide = Image.new("RGBA", (max(spec.get("size", 0), im.width), im.height))
        wide.paste(im, (0, 0))
        _frames[hero, n] = apply(hero, spec, wide, spec.get("pre", {}).get(str(n), []))
    return _frames[hero, n]


def apply(hero, spec, im, ops):
    for op in ops:
        a = np.array(im)
        if op[0] == "copy":
            other = np.array(frame(hero, op[1], spec))
            m = area(im.size, op[2]) & (other[..., 3] > 0)
            part = np.zeros_like(a)
            part[m] = other[m]
            part = Image.fromarray(part).transform(im.size, Image.AFFINE, (1, 0, -op[3], 0, 1, -op[4]))
            im.alpha_composite(part)
            a = np.array(im)
            edge(a, np.array(part)[..., 3] > 0)
        elif op[0] == "limb":
            other = np.array(frame(hero, op[1], spec))
            part = limb(other, area(im.size, op[2]), op[3], op[4], -1 if len(op) > 5 else 1)
            im.alpha_composite(Image.fromarray(part))
            a = np.array(im)
            edge(a, part[..., 3] > 0)
        elif op[0] == "paint":
            m = area(im.size, op[1])
            a[m] = (*op[2], 255)
            edge(a, m)
        elif op[0] == "erase":
            a[area(im.size, op[1])] = 0
        elif op[0] == "mend":
            mend(a, op[1], op[2], [np.array(frame(hero, n, spec)) for n in (op[3] if len(op) > 3 else spec["clean"])])
        elif op[0] == "near":
            m = stroke(im.size, op[1], op[2])
            a[m] = np.roll(a, (-op[4], -op[3]), (0, 1))[m]
        elif op[0] == "dot":
            for x, y in op[1]:
                a[y, x] = (*op[2], 255) if op[2] else 0
        elif op[0] == "shift":
            moved = Image.new("RGBA", im.size)
            moved.paste(im, (op[1], op[2]))
            a = np.array(moved)
        im = Image.fromarray(a)
    return im


def build_pose(hero, spec, name):
    pose = dict(spec["poses"][name])
    ops = pose.pop("ops", [])
    while "like" in pose:
        base = spec["poses"][pose.pop("like")]
        ops = base.get("ops", []) + ops
        pose = {**{k: v for k, v in base.items() if k != "ops"}, **pose}
    im = apply(hero, spec, frame(hero, pose["src"], spec).copy(), ops)
    im = tidy(im)
    pose.setdefault("tips", find_tips(np.array(im), *pose["bow"]))
    tips = [list(p) for p in pose["tips"]]
    px = pose.get("bend", 0)
    if px:
        a = np.array(im)
        bend(a, pose, px)
        im = Image.fromarray(a)
        tips = [[x - px, y] for x, y in tips]
    im = tidy(im)
    bare = im.copy()
    hand = pose.get("hand")
    if hand:
        im = string(im, [tips[0], hand, tips[1]])
    else:
        slack = pose.get("slack", 0)
        mid = [(tips[0][0] + tips[1][0]) // 2 + slack, (tips[0][1] + tips[1][1]) // 2]
        im = string(im, [tips[0], mid, tips[1]] if slack else tips)
    if hand and pose.get("arrow"):
        im.alpha_composite(ARROW, (hand[0] - 1, pose["arrow"] - ARROW.height // 2))
    if hand and pose.get("fist"):
        x, y, r = pose["fist"]
        yy, xx = np.mgrid[0:im.height, 0:im.width]
        m = (xx - x) ** 2 + (yy - y) ** 2 <= r * r + 1
        a, b = np.array(im), np.array(bare)
        m &= b[..., 3] > 0
        a[m] = b[m]
        im = Image.fromarray(a)
    return im


def shot(spec):
    """The middle of the arrow while the bow is held."""
    pose = dict(spec["poses"]["full"])
    while "like" in pose:
        pose = {**spec["poses"][pose.pop("like")], **pose}
    return [pose["hand"][0] - 1 + ARROW.width // 2, pose["arrow"]]


def tidy(im):
    """Drop specks of a few pixels that hang loose around the hero."""
    a = np.array(im)
    lab, n = ndimage.label(a[..., 3] > 0, np.ones((3, 3), bool))
    size = np.bincount(lab.ravel())
    small = np.nonzero(size < 8)[0]
    a[np.isin(lab, small[small > 0])] = 0
    return Image.fromarray(a)


def main():
    argv = sys.argv[1:]
    sheet = argv[argv.index("--sheet") + 1] if "--sheet" in argv else ""
    if sheet:
        i = argv.index("--sheet")
        del argv[i:i + 2]
    table = json.load(open(os.path.join(ROOT, "tools/art/bow_draw.json")))
    play = table["_play"]
    swings = json.load(open(SWINGS))
    for hero in argv or [h for h in table if h[0] != "_"]:
        spec = table[hero]
        names = play["frames"]
        ims = [build_pose(hero, spec, n) for n in names]
        if sheet:
            z = 3
            W, H = ims[0].size
            s = Image.new("RGBA", (W * z * 5, H * z * -(-len(ims) // 5)), (74, 58, 82, 255))
            for i, im in enumerate(ims):
                s.alpha_composite(im.resize((W * z, H * z), Image.NEAREST), (i % 5 * W * z, i // 5 * H * z))
            s.save(os.path.join(sheet, hero + "-bow.png"))
            print(hero, s.size)
            continue
        d = os.path.join(OUT, hero, "bow")
        for i, im in enumerate(ims):
            im.save(os.path.join(d, "attack_%02d.png" % i))
        swings["swings"][hero]["bow"]["attack"] = {
            "frames": len(ims), "fps": play["fps"], "order": play["order"], "release": play["release"], "load": play["load"],
            "shot": shot(spec)}
        print(hero, "bow:", len(ims), "frames")
    if not sheet:
        json.dump(swings, open(SWINGS, "w"), indent=1)


if __name__ == "__main__":
    main()
