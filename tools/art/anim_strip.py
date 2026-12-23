"""Turn PixelLab animate-with-text frames into one game strip.
usage: python3 tools/art/anim_strip.py frames_prefix out.png [--skip-first]

Reads frames_prefix-00.png ... and frames_prefix-canvas.json (tools/art/pl_anim.py),
cleans every frame onto the house rules (alpha 0/255, specks under 6 px
gone), crops all frames to their shared bounding box and lays them out left
to right at 1:1, wrapping wide strips to fit a 2048-pixel texture.
Prints a JSON line for content/fighter_anims.json:
  {"strip": ..., "frames": n, "size": [w, h], "anchor": [x, y], "reach": i}
anchor = where the idle sprite's top-left sits inside a frame, so the game
can line a frame up with the still sprite; reach = the frame that sticks
out furthest in front (the art faces right unless --faces-left), used as
the moment an attack lands.
"""
import sys, json, glob, argparse
import numpy as np
from PIL import Image
from scipy import ndimage

ap = argparse.ArgumentParser()
ap.add_argument("prefix"); ap.add_argument("out")
ap.add_argument("--faces-left", action="store_true")
ap.add_argument("--res", default="")
a = ap.parse_args()
meta = json.load(open(a.prefix + "-canvas.json"))
files = sorted(glob.glob(a.prefix + "-[0-9][0-9].png"))
frames = []
for f in files:
    x = np.array(Image.open(f).convert("RGBA"))
    x[..., 3] = np.where(x[..., 3] >= 128, 255, 0)
    op = x[..., 3] == 255
    lab, n = ndimage.label(op, structure=np.ones((3, 3)))
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        for i, s in enumerate(sizes, 1):
            if s < 6:
                op[lab == i] = False
    x[~op] = 0
    frames.append(x)
# the first frame is the still sprite itself: keep it exact
first = np.zeros_like(frames[0])
sp = np.array(Image.open(a.prefix + "-first.png").convert("RGBA"))
frames[0] = sp
union = np.zeros(frames[0].shape[:2], bool)
for x in frames:
    union |= x[..., 3] > 0
ys, xs = np.nonzero(union)
x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
fw, fh = x1 - x0, y1 - y0
columns = len(frames)
if fw * columns > 2048:
    columns = min(2048 // fw, int(np.ceil(np.sqrt(len(frames)))))
if not columns or ((len(frames) + columns - 1) // columns) * fh > 2048:
    sys.exit("Clip exceeds the mobile texture limit")
strip = Image.new("RGBA", (fw * columns, fh * ((len(frames) + columns - 1) // columns)))
reach, best = 0, -1
for i, x in enumerate(frames):
    strip.paste(Image.fromarray(x[y0:y1, x0:x1]), ((i % columns) * fw, (i // columns) * fh))
    cols = np.nonzero((x[..., 3] > 0).any(0))[0]
    if len(cols):
        ext = (meta["canvas"] - cols.min()) if a.faces_left else cols.max()
        if ext > best:
            best, reach = ext, i
strip.save(a.out)
print(json.dumps({"strip": a.res or a.out, "frames": len(frames), "size": [int(fw), int(fh)],
                  "anchor": [int(meta["ox"] - x0), int(meta["oy"] - y0)], "reach": reach}))
