"""Clean a character sprite onto the house rules (docs/character-art.md).
usage: python3 tools/art/clean.py in.png out.png [--outline] [--pad N]

  - alpha snapped to 0 or 255 (no half-see-through pixels)
  - detached specks under 6 px removed
  - spur pixels (opaque, at most one opaque 4-neighbour, on the silhouette
    edge) removed, twice
  - --outline: silhouette edge pixels that are not already dark become a
    dark shade of their own colour (value 0.28 of the original), so every
    sprite has the same closed dark outline without changing its size
  - cropped to the body with N px of empty border (default 1)
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage


def clean(im, outline=False, pad=1):
    a = np.array(im.convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    op = a[..., 3] == 255
    lab, n = ndimage.label(op, structure=np.ones((3, 3)))
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        for i, s in enumerate(sizes, 1):
            if s < 6:
                op[lab == i] = False
    for _ in range(2):
        p = np.pad(op, 1)
        nb = p[:-2, 1:-1].astype(int) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
        op &= ~(nb <= 1)
    a[..., 3] = np.where(op, 255, 0)
    a[~op, :3] = 0
    if outline:
        edge = op & ~ndimage.binary_erosion(op)
        rgb = a[..., :3].astype(float)
        v = rgb.max(axis=2) / 255.0
        fix = edge & (v >= 0.3)
        rgb[fix] = rgb[fix] * 0.28
        a[..., :3] = rgb.round().astype(np.uint8)
    ys, xs = np.nonzero(op)
    box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    out = Image.fromarray(a).crop(box)
    full = Image.new("RGBA", (out.width + 2 * pad, out.height + 2 * pad), (0, 0, 0, 0))
    full.paste(out, (pad, pad))
    return full


if __name__ == "__main__":
    args = [x for x in sys.argv[1:] if not x.startswith("--")]
    pad = int(sys.argv[sys.argv.index("--pad") + 1]) if "--pad" in sys.argv else 1
    if "--pad" in sys.argv:
        args.remove(str(pad))
    clean(Image.open(args[0]), "--outline" in sys.argv, pad).save(args[1])
