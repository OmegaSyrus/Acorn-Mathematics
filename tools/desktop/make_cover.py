"""Builds the 1280x720 cover for launchers (MAXX on tester1): the menu's oak
hill, the robot dragon and Ellwynn on the right, the title top right, and
the bottom left left plain for the launcher's own label.
    python3 -I tools/desktop/make_cover.py build/linux/acorn-math/cover.png
"""
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = __file__.rsplit("/tools/", 1)[0]
out = sys.argv[1]
bg = Image.open(ROOT + "/art/menu/oak-hill.png").convert("RGB")
bg = bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST)
x0, y0 = (bg.width - 1280) // 2, (bg.height - 720) // 2
cover = bg.crop((x0, y0, x0 + 1280, y0 + 720)).convert("RGBA")


def paste(path, scale, right, bottom):
    im = Image.open(ROOT + path).convert("RGBA")
    bbox = im.getbbox()
    im = im.crop(bbox)
    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    cover.alpha_composite(im, (right - im.width, bottom - im.height))


paste("/art/ellwynn/fullbody-closed.png", 2, 1250, 700)
paste("/art/lava/robodragon.png", 3, 960, 700)
d = ImageDraw.Draw(cover)
font = ImageFont.truetype("/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf", 120)
d.text((1240, 40), "Acorn Math", font=font, anchor="ra", fill=(255, 150, 40),
       stroke_width=10, stroke_fill=(30, 15, 20))
cover.convert("RGB").save(out)
print(out, cover.size)
