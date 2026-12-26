"""Builds the 1104x784 cover for launchers (MAXX on tester1: a 276x196 tile,
cropped from the middle; it fades the lower half and writes the name there,
so the picture sits in the upper half and carries no title): the menu's oak
hill with the robot dragon and Ellwynn.
    python3 -I tools/desktop/make_cover.py build/linux/acorn-math/cover.png
"""
import sys
from PIL import Image

ROOT = __file__.rsplit("/tools/", 1)[0]
W, H = 1104, 784
out = sys.argv[1]
bg = Image.open(ROOT + "/art/menu/oak-hill.png").convert("RGB")
bg = bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST)  # 1440x810
x0 = (bg.width - W) // 2
cover = bg.crop((x0, bg.height - H, x0 + W, bg.height)).convert("RGBA")


def paste(path, scale, cx, bottom):
    im = Image.open(ROOT + path).convert("RGBA")
    im = im.crop(im.getbbox())
    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    cover.alpha_composite(im, (cx - im.width // 2, bottom - im.height))


# both stand in the meadow, big enough that their faces are in the upper half
# (the launcher fades the lower half under the name)
paste("/art/lava/robodragon.png", 4, 560, 720)
paste("/art/ellwynn/fullbody-closed.png", 2, 900, 700)
cover.convert("RGB").save(out)
print(out, cover.size)
