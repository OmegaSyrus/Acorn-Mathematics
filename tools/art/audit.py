"""Character art audit: one line per sprite with the numbers that show
pixel artifacts and grid drift. Run: python3 tools/art/audit.py [--json out.json]

Checks (all on the PNG as stored, 1 art px = 1 unit):
  semi    pixels with alpha strictly between 0 and 255 (should be 0)
  specks  detached islands of opaque pixels smaller than 6 px (stray dots)
  lone    opaque pixels with at most one opaque 4-neighbour (spurs, single-pixel noise)
  block   share of the sprite that is made of 2x2 same-colour blocks on one
          grid phase: near 1.0 means the art was upscaled 2x (chunky pixels)
  near    pairs of palette colours closer than 6/255 per channel (muddy
          near-duplicates left by AI generation)
  outline share of the silhouette edge that is dark (value < 0.3)
  pad     empty rows/cols around the body (canvas should hug the body)
"""
import sys, json, glob, os
from PIL import Image
import numpy as np
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")


def audit(path):
    im = np.array(Image.open(path).convert("RGBA"))
    a = im[..., 3]
    op = a == 255
    semi = int(((a > 0) & (a < 255)).sum())
    lab, n = ndimage.label(a > 0, structure=np.ones((3, 3)))
    sizes = ndimage.sum(np.ones_like(a), lab, range(1, n + 1)) if n else []
    specks = int(sum(1 for s in sizes if s < 6))
    nb = np.zeros(a.shape, int)
    p = np.pad(op, 1)
    nb = p[:-2, 1:-1].astype(int) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
    lone = int((op & (nb <= 1)).sum())
    rgb = im[..., :3].astype(int)
    best = 0.0
    total = max(1, op.sum())
    for oy in (0, 1):
        for ox in (0, 1):
            r = rgb[oy:, ox:]; o = op[oy:, ox:]
            h, w = (r.shape[0] // 2) * 2, (r.shape[1] // 2) * 2
            r = r[:h, :w]; o = o[:h, :w]
            q = r.reshape(h // 2, 2, w // 2, 2, 3)
            qo = o.reshape(h // 2, 2, w // 2, 2).all(axis=(1, 3))
            same = (q == q[:, :1, :, :1]).all(axis=(1, 3, 4)) & qo
            best = max(best, same.sum() * 4 / total)
    cols = np.unique(rgb[op].reshape(-1, 3), axis=0)
    near = 0
    if len(cols) < 400:
        d = np.abs(cols[:, None, :] - cols[None, :, :]).max(axis=2)
        near = int(((d > 0) & (d < 6)).sum() // 2)
    edge = op & ~ndimage.binary_erosion(op)
    v = rgb.max(axis=2) / 255.0
    outline = float((v[edge] < 0.3).mean()) if edge.any() else 0.0
    ys, xs = np.nonzero(a)
    H, W = a.shape
    pad = (int(xs.min()), int(ys.min()), int(W - 1 - xs.max()), int(H - 1 - ys.max())) if len(xs) else (0, 0, 0, 0)
    return {"file": os.path.relpath(path, ROOT), "size": [W, H],
            "body": [int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)] if len(xs) else [0, 0],
            "colors": int(len(cols)), "semi": semi, "specks": specks, "lone": lone,
            "block": round(best, 2), "near": near, "outline": round(outline, 2), "pad": pad}


def character_files():
    pats = ["art/heroes/*.png", "art/lava/*.png", "art/crystal/*.png", "art/bog/*.png",
            "art/mushroom/*.png", "art/space/*.png", "art/weapons/*.png"]
    skip = ("die-", "rock-", "tile-", "strip", "-bg", "bg.", "treasure", "ceiling", "stalagmite",
            "gem", "crystal.png", "crystal-24", "brooch", "leaf", "feather", "log-", "peat-",
            "tussock", "cap-", "stone-", "chest", "marker", "slime-", "-arm", "fenrir-paw", "hammer")
    out = []
    for p in pats:
        for f in sorted(glob.glob(os.path.join(ROOT, p))):
            if any(s in os.path.basename(f) for s in skip):
                continue
            out.append(f)
    return out


if __name__ == "__main__":
    rows = [audit(f) for f in character_files()]
    print(f"{'file':40s} {'size':>9s} {'cols':>4s} {'semi':>4s} {'spk':>3s} {'lone':>4s} {'blk':>4s} {'near':>4s} {'out':>4s} pad")
    for r in rows:
        print(f"{r['file'][4:]:40s} {r['size'][0]:>4d}x{r['size'][1]:<4d} {r['colors']:>4d} {r['semi']:>4d} {r['specks']:>3d} {r['lone']:>4d} {r['block']:>4.2f} {r['near']:>4d} {r['outline']:>4.2f} {r['pad']}")
    if "--json" in sys.argv:
        json.dump(rows, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)
