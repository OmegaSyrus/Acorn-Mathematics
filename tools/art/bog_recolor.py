"""Bog recolour (Terrence 2026-12-13): the Bog was too washed out; foliage
greener with some yellow, water bluer, and the stones in better contrast.

Free palette work, no generation: each backdrop pixel keeps its brightness
and gets a new hue and saturation by region (sky, water, land/foliage).
Stones get brighter, richer colour and a 1 px dark outline.

    python3 tools/art/bog_recolor.py ORIG_DIR art/bog
ORIG_DIR holds the untouched PixelLab files (bog-bg.png, fight-bg.png,
treasure-room.png, the six stones and half/ twins); the originals are kept in
the project folder at sum-dungeon/art-bog/pre-recolor-2026-12-13/.
"""
import colorsys
import os
import sys

from PIL import Image, ImageDraw

SRC, DST = sys.argv[1], sys.argv[2]


def hsv(c):
    return colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)


def rgb(h, s, v):
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v)))
    return (round(r * 255), round(g * 255), round(b * 255))


def lerp(a, b, t):
    return a + (b - a) * t


def foliage(v):
    """Dark = deep green, light = yellow-green (sedge, moss in the light)."""
    t = min(1.0, v / 0.6)
    h = lerp(118, 72, t) / 360
    s = lerp(0.45, 0.62, min(1.0, v / 0.25))
    if v < 0.1:
        s = 0.45
    return rgb(h, s, v * lerp(1.05, 1.15, t))


def water(v):
    h = lerp(214, 200, min(1.0, v / 0.7)) / 360
    s = 0.62 if v < 0.5 else lerp(0.62, 0.3, (v - 0.5) / 0.4)
    return rgb(h, s, v * 1.08)


def sky(v):
    return rgb(206 / 360, lerp(0.4, 0.22, v), v * 1.04)


def far(v):
    """Distant hills and tree line in the haze: a cool sea green."""
    return rgb(160 / 360, 0.32, v * 1.05)


def blend(cols, ws):
    tot = sum(ws)
    return tuple(round(sum(c[i] * w for c, w in zip(cols, ws)) / tot) for i in range(3))


def region_masks(size, water_poly, sky_y, far_y):
    """Water (polygon), sky (above sky_y) and the far band (sky_y..far_y)."""
    wm = Image.new("L", size, 0)
    ImageDraw.Draw(wm).polygon(water_poly, fill=255)
    return wm


def recolour_bg(name, water_poly, sky_y, far_y, seam):
    im = Image.open(os.path.join(SRC, name)).convert("RGBA")
    W, H = im.size
    wm = region_masks(im.size, water_poly, sky_y, far_y).load()
    px = im.load()
    out = Image.new("RGBA", im.size)
    op = out.load()

    def weights(x, y, v):
        w = 1.0 if wm[x, y] else 0.0
        if y < sky_y or v > 0.8:
            # up top (and the moon) is sky, but for the near-black trees
            # standing in it
            s = 1.0 if v > 0.2 else 0.0
            return (0.0, s, 0.0, 1.0 - s)
        if v > 0.5 and not w:
            # pale glints down in the land are water and mist catching light
            return (1.0, 0.0, 0.0, 0.0)
        if y < far_y and not w:
            f = 1.0 if v > 0.3 else 0.35
            return (0.0, 0.0, f, 1.0 - f)
        return (w, 0.0, 0.0, 1.0 - w)

    for y in range(H):
        for x in range(W):
            c = px[x, y]
            v = hsv(c)[2]
            ws = weights(x, y, v)
            if seam:
                # a seamless tile: blend each edge column toward the other
                # side's regions so the tiles still meet without a step
                k = 16
                if x < k or x >= W - k:
                    ox = W - 1 - x if x < k else W - 1 - x
                    ox = (W - 1) if x < k else 0
                    wo = weights(ox, y, hsv(px[ox, y])[2])
                    d = x if x < k else W - 1 - x
                    t = 0.5 + 0.5 * d / k
                    ws = tuple(a * t + b * (1 - t) for a, b in zip(ws, wo))
            if v < 0.1:
                # the darkest silhouettes: one deep blue-green everywhere
                col = rgb(170 / 360, 0.5, v)
            else:
                col = blend([water(v), sky(v), far(v), foliage(v)], ws)
            op[x, y] = col + (c[3],)
    out.save(os.path.join(DST, name))


def recolour_room(name):
    """The fight room: the grey-teal woods turn green, the haze a cool sea
    green, the brown earth stays but is a little richer."""
    im = Image.open(os.path.join(SRC, name)).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            h, s, v = hsv((r, g, b))
            if 150 <= h * 360 <= 250 or s < 0.08:
                # the haze a cool blue-teal mist, so the pale green spirits
                # (wisps, nixie) still stand off it
                col = rgb(192 / 360, 0.3, v * 0.92) if v > 0.36 else foliage(v)
                if y > 212 and v > 0.22:
                    col = water(v)  # the puddles on the path
                if v < 0.1:
                    col = rgb(170 / 360, 0.5, v)
            else:
                col = rgb(h, min(1.0, s * 1.2), v * 1.05)
            px[x, y] = col + (a,)
    im.save(os.path.join(DST, name))


def stone(rel):
    im = Image.open(os.path.join(SRC, rel)).convert("RGBA")
    W, H = im.size
    px = im.load()
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    op = out.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = hsv((r, g, b))
            hd = h * 360
            if 60 <= hd <= 160 and s > 0.15:
                # moss and grass: brighter, a touch yellower
                col = rgb((hd - 8) / 360, min(1.0, s * 1.2), min(1.0, v * 1.4 + 0.04))
            elif 170 <= hd <= 240:
                # the water ring the stone sits in: bluer, like the new water
                col = rgb(208 / 360, max(s, 0.5), v * 1.2)
            else:
                # earth, bark, peat and mushrooms: lifted so they read on the water
                col = rgb(h, min(1.0, s * 1.15), min(1.0, v * 1.35 + 0.03))
            op[x, y] = col + (a,)
    # a 1 px dark outline round the whole stone so it stands off the water
    edge = (8, 14, 24, 255)
    o2 = out.copy()
    p2 = o2.load()
    for y in range(H):
        for x in range(W):
            if op[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and op[nx, ny][3] > 128:
                    p2[x, y] = edge
                    break
    o2.save(os.path.join(DST, rel))


if __name__ == "__main__":
    # crossing backdrop: the river from the moon down to the open water
    recolour_bg("bog-bg.png", [(92, 166), (140, 152), (236, 148), (268, 152), (262, 170), (250, 184),
            (330, 190), (480, 193), (480, 270), (175, 270), (148, 238), (98, 214)], 118, 152, True)
    recolour_room("fight-bg.png")
    for n in ["tussock-0", "tussock-1", "log-0", "log-1", "peat-0", "peat-1"]:
        stone(n + ".png")
        stone("half/" + n + ".png")
