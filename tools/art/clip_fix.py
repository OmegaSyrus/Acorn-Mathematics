"""Hand repairs to the hero clips, kept as a list so they can be run again.

  python3 tools/art/clip_fix.py [HERO [WEAPON]]     apply tools/art/clip_fixes.json

hero_clips.py `build` rewrites a clip from the raw PixelLab frames, so it calls
this afterwards. Every step only looks at the clip itself and gives the same
result when it runs twice.

clip_fixes.json: {"hero/weapon": {"steps": [ ... ], "moved": [dx, dy]}}, steps
in order (moved: how far `redo` pushed the clip's corner since they were drawn):
  {"op": "leg",   "frames": [..], "poly": [[x, y], ..], "keep": "gryphon"}
        rub out an extra limb inside the polygon, keep what is behind it (the
        colours in KEEP[keep]) and draw the dark outline again along the cut
  {"op": "cut",   "frames": [..], "poly": [[x, y], ..], "colours": [[r, g, b], ..]}
        clear everything inside the polygon (only these colours, if given)
  {"op": "paint", "frames": [..], "poly": [..], "colour": [r, g, b], "holes": true}
        fill the see-through pixels in the polygon (holes: only those the
        sprite closes in, never the space around it)
  {"op": "patch", "frames": [..], "from": "hit_05", "poly": [..], "shift": [dx, dy]}
        copy that part of another frame over this one
  {"op": "hold",  "frames": {"hit_02": "hit_04"}, "lean": {"hit_02": 2}}
        show a good frame in place of a broken one; lean moves the head that
        many pixels back and keeps the feet still
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FIXES = os.path.join(ROOT, "tools/art/clip_fixes.json")
EIGHT = np.ones((3, 3), bool)

# what an extra limb may be standing in front of: (colours, outline colour)
KEEP = {
    "gryphon": {
        "colours": [(210, 170, 135), (225, 192, 161), (240, 208, 182), (252, 243, 217),
                    (250, 240, 200), (194, 154, 126), (167, 129, 106), (233, 179, 106)],
        "outline": (44, 22, 20),
    },
}
# the near front leg ends in a yellow foot that the extra leg stands behind
KEEP["gryphon-foot"] = {**KEEP["gryphon"], "colours": KEEP["gryphon"]["colours"] + [
    (251, 199, 73), (227, 150, 51), (206, 134, 55)]}
KEEP["gryphon-head"] = {**KEEP["gryphon"], "scarf": False}


def inside(shape, poly):
    im = Image.new("1", (shape[1], shape[0]))
    ImageDraw.Draw(im).polygon([tuple(p) for p in poly], fill=1, outline=1)
    return np.array(im)


def leg(a, poly, keep):
    rule = KEEP[keep]
    m = inside(a.shape, poly) & (a[..., 3] > 0)
    px = a[..., :3].astype(np.int32)
    kept = np.zeros(m.shape, bool)
    for c in rule["colours"]:
        kept |= ((px - np.array(c)) ** 2).sum(-1) < 24 ** 2
    kept |= (px.max(-1) - px.min(-1) < 26) & (px.max(-1) > 80)          # steel
    if rule.get("scarf", True):
        kept |= (px[..., 0] > 80) & (px[..., 1] < 45)
    dark = px.max(-1) < 80
    kept &= ~dark
    # a few loose pixels of a kept colour are shading on the leg, not the body
    body = (a[..., 3] > 0) & ~dark & (kept | ~m)
    lab, n = ndimage.label(body)
    if n:
        sizes = ndimage.sum(body, lab, range(1, n + 1))
        kept &= ~np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s < 12])
    solid = (a[..., 3] > 0) & ~dark & (kept | ~m)
    line = m & dark & ndimage.binary_dilation(solid & kept, EIGHT)
    gone = m & ~kept & ~line
    a[gone] = 0
    # close the outline where the body now meets thin air
    edge = solid & ndimage.binary_dilation(gone)
    a[edge, :3] = rule["outline"]
    return a


def cut(a, poly, colours=None):
    m = inside(a.shape, poly)
    if colours:
        px = a[..., :3].astype(np.int32)
        hit = np.zeros(m.shape, bool)
        for c in colours:
            hit |= ((px - np.array(c)) ** 2).sum(-1) < 12 ** 2
        m &= hit
    a[m] = 0
    return a


def paint(a, poly, colour, holes=True):
    empty = a[..., 3] == 0
    m = inside(a.shape, poly) & empty
    if holes:
        lab, _ = ndimage.label(np.pad(empty, 1, constant_values=True))
        m &= (lab != lab[0, 0])[1:-1, 1:-1]
    a[m] = (*colour, 255)
    return a


def lean(a, px):
    if not px:
        return a
    ys = np.nonzero((a[..., 3] > 0).any(1))[0]
    top, bottom = ys.min(), ys.max()
    out = np.zeros_like(a)
    for y in range(a.shape[0]):
        k = 0 if y >= bottom else min(px, int(round(px * (bottom - y) / max(1, bottom - top))))
        out[y, :a.shape[1] - k] = a[y, k:]
    return out


def dust(a):
    """No 1-4 pixel islands (tools/battery/art_check.py)."""
    lab, n = ndimage.label(a[..., 3] > 0)
    if n:
        sizes = ndimage.sum(a[..., 3] > 0, lab, range(1, n + 1))
        a[np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s <= 4])] = 0
    return a


def moved(clip, dx, dy):
    """hero_clips.py `redo` made the frames bigger on the left and top."""
    d = json.load(open(FIXES))
    if clip in d:
        was = d[clip].get("moved", [0, 0])
        d[clip]["moved"] = [was[0] + dx, was[1] + dy]
        write(d)


def write(d):
    """One step a line, so a change to one frame is a one line change."""
    clips = []
    for clip, v in d.items():
        steps = ",\n  ".join(json.dumps(s) for s in v["steps"])
        tail = f', "moved": {json.dumps(v["moved"])}' if "moved" in v else ""
        clips.append(f' {json.dumps(clip)}: {{"steps": [\n  {steps}\n ]{tail}}}')
    with open(FIXES, "w") as f:
        f.write("{\n" + ",\n".join(clips) + "\n}\n")


def apply(clip, steps, by=(0, 0)):
    folder = os.path.join(ROOT, "art/heroes/clips", clip)
    frames = {f"{k}_{i:02d}": np.array(Image.open(os.path.join(folder, f"{k}_{i:02d}.png")).convert("RGBA"))
              for k in ("attack", "hit") for i in range(8)}
    changed = set()
    for s in steps:
        if "poly" in s:
            s = {**s, "poly": [[x + by[0], y + by[1]] for x, y in s["poly"]]}
        if s["op"] == "hold":
            good = {src: frames[src].copy() for src in s["frames"].values()}
            for dst, src in s["frames"].items():
                if src in s["frames"]:
                    raise SystemExit(f"{clip}: {dst} holds {src}, which is replaced itself")
                frames[dst] = lean(good[src].copy(), s.get("lean", {}).get(dst, 0))
                changed.add(dst)
            continue
        for f in s["frames"]:
            a = frames[f]
            if s["op"] == "leg":
                a = leg(a, s["poly"], s["keep"])
            elif s["op"] == "cut":
                a = cut(a, s["poly"], s.get("colours"))
            elif s["op"] == "paint":
                a = paint(a, s["poly"], s["colour"], s.get("holes", True))
            elif s["op"] == "patch":
                dx, dy = s.get("shift", [0, 0])
                src = frames[s["from"]]
                m = inside(src.shape, s["poly"])
                ys, xs = np.nonzero(m)
                ok = (ys + dy >= 0) & (ys + dy < a.shape[0]) & (xs + dx >= 0) & (xs + dx < a.shape[1])
                a[ys[ok] + dy, xs[ok] + dx] = src[ys[ok], xs[ok]]
            else:
                raise SystemExit(f"{clip}: no such step {s['op']}")
            frames[f] = dust(a)
            changed.add(f)
    for f in sorted(changed):
        Image.fromarray(frames[f]).save(os.path.join(folder, f + ".png"))
    return sorted(changed)


def run(hero="", weapon=""):
    for clip, d in json.load(open(FIXES)).items():
        h, w = clip.split("/")
        if (not hero or h == hero) and (not weapon or w == weapon):
            print("fixed", clip, len(apply(clip, d["steps"], d.get("moved", (0, 0)))), "frames")


if __name__ == "__main__":
    run(*sys.argv[1:3])
