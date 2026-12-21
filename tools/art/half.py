"""2:1 pixel-art reduction for the half-size crossings (art grid plan 2026-11-24).
Each 2x2 block becomes one pixel: opaque when 2+ of its 4 are opaque; colour =
the most common colour in the block, ties broken toward the darkest (keeps the
line work). Then the silhouette gets a clean 1 px outline in the sprite's own
outline colour.  usage: python3 half.py in.png out.png [--no-outline]"""
import sys
import numpy as np
from PIL import Image
from collections import Counter

def lum(c): return 0.299*c[0]+0.587*c[1]+0.114*c[2]

def reduce(im, outline=True):
    a = np.array(im.convert("RGBA"))
    h, w = a.shape[:2]
    if h % 2: a = np.vstack([a, np.zeros((1, w, 4), a.dtype)]); h += 1
    if w % 2: a = np.hstack([a, np.zeros((h, 1, 4), a.dtype)]); w += 1
    op = a[..., 3] > 127
    # the outline colour: the most common colour on the silhouette edge
    edge = op & ~(np.roll(op, 1, 0) & np.roll(op, -1, 0) & np.roll(op, 1, 1) & np.roll(op, -1, 1))
    oc = Counter(map(tuple, a[edge][:, :3])).most_common(1)[0][0] if edge.any() else (0, 0, 0)
    out = np.zeros((h // 2, w // 2, 4), np.uint8)
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            blk = [tuple(a[y+dy, x+dx, :3]) for dy in (0, 1) for dx in (0, 1) if op[y+dy, x+dx]]
            if len(blk) < 2: continue
            cnt = Counter(blk); best = max(cnt.values())
            col = min([c for c in cnt if cnt[c] == best], key=lum)
            out[y//2, x//2] = (*col, 255)
    if outline:
        o = out[..., 3] > 0
        inner = o & np.roll(o, 1, 0) & np.roll(o, -1, 0) & np.roll(o, 1, 1) & np.roll(o, -1, 1)
        ring = o & ~inner
        out[ring, :3] = oc
    return Image.fromarray(out, "RGBA")

if __name__ == "__main__":
    reduce(Image.open(sys.argv[1]), "--no-outline" not in sys.argv).save(sys.argv[2])
