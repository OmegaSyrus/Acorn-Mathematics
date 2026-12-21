"""Find a hero sprite's grip hand: the front-most opaque pixels between 35%
and 62% of its height (the forward arm of the shared pose, sprites face right).
usage: python3 tools/art/find_grip.py art/heroes/fox.png ... -> prints [x, y]"""
import sys
import numpy as np
from PIL import Image


def find_grip(path):
    a = np.array(Image.open(path).convert("RGBA"))[..., 3] > 0
    h = a.shape[0]
    y0, y1 = int(h * 0.35), int(h * 0.62)
    band = a[y0:y1]
    xm = int(np.nonzero(band.any(0))[0].max())
    ys, _ = np.nonzero(band[:, xm - 9:xm + 1])
    return [xm - 5, int(y0 + ys.mean())]


if __name__ == "__main__":
    for p in sys.argv[1:]:
        print(p, find_grip(p))
