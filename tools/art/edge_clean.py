"""Clean ragged edges off a light-coloured hero's clip frames (2026-12-27,
Terrence on the bunny's bow: "minus the artifacts around the edges").

  python3 tools/art/edge_clean.py HERO WEAPON [--sheet OUT.png]

PixelLab left white specks around the ears and stretches where the white fur
has no dark outline. This drops the specks outside the outline and closes it where it is missing,
and takes brown leftovers of a baked string off the arms. Thin lines
(the bow string) are left alone, and running it twice changes nothing. Run it
again after anything that rewrites the frames (hero_clips.py, bow_draw.py).
"""
import glob
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def solid_blocks(on):
    """Pixels that are part of a filled 2x2 square: the body, not a line."""
    q = on[:-1, :-1] & on[1:, :-1] & on[:-1, 1:] & on[1:, 1:]
    out = np.zeros_like(on)
    for dy in (0, 1):
        for dx in (0, 1):
            out[dy:dy + q.shape[0], dx:dx + q.shape[1]] |= q
    return out


def clean(a, dark):
    a = a.copy()
    a[a[..., 3] <= 127] = 0
    a[a[..., 3] > 127, 3] = 255
    on = a[..., 3] > 0
    light = on & (a[..., :3].min(-1) > 150)
    # short light bits sticking out of the body
    held = keep(a)
    lab, n = ndimage.label(light & ~solid_blocks(on) & ~held, np.ones((3, 3)))
    if n:
        size = ndimage.sum(light, lab, range(1, n + 1))
        a[np.isin(lab, [i + 1 for i, s in enumerate(size) if s < 8]) & ~held] = 0
    # little white blobs on the far side of the outline
    on = a[..., 3] > 0
    open_ = np.pad(~on, 1, constant_values=True)
    beside = open_[:-2, 1:-1] | open_[2:, 1:-1] | open_[1:-1, :-2] | open_[1:-1, 2:]
    pale = on & (a[..., :3].min(-1) > 200) & ~held
    lab, n = ndimage.label(pale)
    for i in range(1, n + 1):
        blob = lab == i
        if blob.sum() < 10 and (blob & beside).any():
            a[blob] = 0
    # loose specks
    lab, n = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
    size = ndimage.sum(a[..., 3] > 0, lab, range(1, n + 1))
    a[np.isin(lab, [i + 1 for i, s in enumerate(size) if s < 8]) & ~held] = 0
    # fur that meets the background without an outline
    on = a[..., 3] > 0
    open_ = np.pad(~on, 1, constant_values=False)
    beside = open_[:-2, 1:-1] | open_[2:, 1:-1] | open_[1:-1, :-2] | open_[1:-1, 2:]
    light = on & (a[..., :3].min(-1) > 150) & ~keep(a)
    rim = light & beside
    inner = light & ~beside
    fed = np.pad(inner, 1)
    fed = fed[:-2, 1:-1] | fed[2:, 1:-1] | fed[1:-1, :-2] | fed[1:-1, 2:]
    # a light rim pixel with no fur behind it sits outside the outline: a speck
    a[rim & ~fed & solid_blocks(on)] = 0
    a[rim & fed] = (*dark, 255)
    return a


def keep(a):
    """The bow string and the arrow have their own light pixels: not fur."""
    arrow = np.array(Image.open(os.path.join(ROOT, "art/weapons/arrow.png")).convert("RGBA"))
    cols = {tuple(int(v) for v in c) for c in arrow[arrow[..., 3] > 127][:, :3]} | {(232, 220, 192)}
    cols = {c for c in cols if not (c[0] > 245 and c[1] > 245 and c[2] > 245)}
    out = np.zeros(a.shape[:2], bool)
    for c in cols:
        out |= (a[..., :3] == c).all(-1)
    return out


STUBS = [(74, 37, 13), (91, 51, 24)]  # what is left of a string baked over an arm


def mend_stubs(a):
    """A 1 px brown line across white fur: put the fur and outline back."""
    on = a[..., 3] > 0
    brown = np.zeros_like(on)
    for c in STUBS:
        brown |= on & (a[..., :3] == c).all(-1)
    fur = on & (a[..., :3].min(-1) > 150)
    left, right = np.zeros_like(on), np.zeros_like(on)
    left[:, 1:], right[:, :-1] = fur[:, :-1], fur[:, 1:]
    lab, n = ndimage.label(brown & ~solid_blocks(brown), np.ones((3, 3)))
    out = a.copy()
    for i in range(1, n + 1):
        line = lab == i
        if (line & left & right).sum() < 3:
            continue
        for y, x in zip(*np.nonzero(line)):
            if fur[y, x - 1] and fur[y, x + 1]:
                out[y, x] = a[y, x - 1]
            elif not on[y, x - 1] and not on[y, x + 1]:
                out[y, x] = 0
            else:
                out[y, x] = a[y, x - 1] if on[y, x - 1] else a[y, x + 1]
    # a lone brown pixel in the middle of the fur
    r, g, b = (a[..., i].astype(int) for i in range(3))
    brown = on & (r > g) & (g >= b) & (r - b > 20) & (r + g + b < 280)
    up, down = np.zeros_like(on), np.zeros_like(on)
    up[1:], down[:-1] = fur[:-1], fur[1:]
    for y, x in zip(*np.nonzero(brown & left & right & up & down)):
        out[y, x] = a[y, x - 1]
    return out


# Spots the rules above cannot tell from the bow's own wood, by frame:
# "mend" takes brown pixels along a line out and fills them from around them;
# "string" redraws a broken string as one line between its two ends.
EXTRA = {
    "bunny/bow": {
        "hit_02": [["mend", (68, 60), (60, 76)], ["patch", (64, 67), (65, 68)]],
        "hit_07": [["mend", (71, 61), (62, 76)]],
        "attack_07": [["mend", (65, 54), (65, 58)], ["string", (57, 21), (56, 91)],
                      ["clear", (60, 56), (60, 57)], ["patch", (60, 59), (60, 61)],
                      ["clear", (77, 54), (77, 59)], ["clear", (77, 66), (78, 66)]],
    },
}


def extra(a, ops):
    a = a.copy()
    h, w = a.shape[:2]
    for op, p, q in ops:
        box = (slice(p[1], q[1] + 1), slice(p[0], q[0] + 1))
        if op == "clear":  # a bit of nothing, both corners included
            a[box] = 0
            continue
        if op == "patch":  # covered by the pixel just left of it
            a[box] = a[p[1], p[0] - 1]
            continue
        m = Image.new("1", (w, h))
        ImageDraw.Draw(m).line([p, q], fill=1, width=5 if op == "mend" else 7)
        line = np.array(m)
        r, g, b = (a[..., i].astype(int) for i in range(3))
        brown = (a[..., 3] > 0) & (r > g) & (g >= b) & (r - b > 20) & (r + g + b < 280)
        if op == "string":
            pale = (a[..., 3] > 0) & (a[..., :3] == (232, 220, 192)).all(-1)
            brown = pale | (brown & (a[..., :3] == (112, 84, 62)).all(-1))
        todo = [(y, x) for y, x in zip(*np.nonzero(line & brown))]
        gone = np.zeros((h, w), bool)
        for y, x in todo:
            gone[y, x] = True
        for y, x in todo:
            # what lies either side of the line, else nothing
            left = next((a[y, x - d] for d in (1, 2, 3) if not gone[y, x - d]), None)
            right = next((a[y, x + d] for d in (1, 2, 3) if not gone[y, x + d]), None)
            solid = left[3] and right[3]
            a[y, x] = left if solid else 0
        if op == "string":
            im = Image.fromarray(a)
            ImageDraw.Draw(im).line([p, q], fill=(232, 220, 192, 255), width=1)
            a = np.array(im)
    return a


def outline_colour(a):
    on = a[..., 3] > 127
    rim = on & ~ndimage.binary_erosion(on)
    tones, n = np.unique(a[rim][:, :3], axis=0, return_counts=True)
    n = np.where(tones.astype(int).sum(1) < 200, n, 0)
    return tuple(int(v) for v in tones[n.argmax()])


def main():
    hero, weapon = sys.argv[1], sys.argv[2]
    paths = sorted(glob.glob(os.path.join(ROOT, "art/heroes/clips", hero, weapon, "*.png")))
    frames = [np.array(Image.open(p).convert("RGBA")) for p in paths]
    dark = outline_colour(frames[0])
    out = []
    for p, a in zip(paths, frames):
        ops = EXTRA.get(hero + "/" + weapon, {}).get(os.path.splitext(os.path.basename(p))[0], [])
        b = a
        for _ in range(8):  # until nothing moves
            c = extra(clean(mend_stubs(b), dark), ops)
            if (c == b).all():
                break
            b = c
        out.append(b)
    for p, a in zip(paths, out):
        Image.fromarray(a).save(p)
    print(hero, weapon, len(paths), "frames,", sum(int((a != b).any(-1).sum()) for a, b in zip(frames, out)), "pixels changed")
    if "--sheet" in sys.argv:
        h, w = out[0].shape[:2]
        s = Image.new("RGBA", (w * 6, h * ((len(out) + 5) // 6)), (40, 110, 60, 255))
        for i, a in enumerate(out):
            s.alpha_composite(Image.fromarray(a), (i % 6 * w, i // 6 * h))
        s.resize((s.width * 4, s.height * 4), Image.NEAREST).save(sys.argv[sys.argv.index("--sheet") + 1])


if __name__ == "__main__":
    main()
