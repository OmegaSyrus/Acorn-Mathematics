"""Builds the Steam library pictures for the Deck package from the game's own
art (docs/steam-deck.md), into tools/desktop/steam-art/:
    portrait.png 600x900, wide.png 920x430, hero.png 1920x620, icon.png 256x256
logo.png is the menu's title on a clear background; Steam lays it over the hero.
Run it again only when the art changes; the pictures are kept in the repo.
    python3 -I tools/desktop/make_steam_art.py
"""
from PIL import Image

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/tools/desktop/steam-art/"


def hill(scale, w, h, x, y):
    """A w by h piece of the menu's oak hill, its pixels `scale` big."""
    bg = Image.open(ROOT + "/art/menu/oak-hill.png").convert("RGBA")
    bg = bg.resize((bg.width * scale, bg.height * scale), Image.NEAREST)
    return bg.crop((x, y, x + w, y + h))


def stand(pic, path, scale, cx, bottom, flip=False):
    im = Image.open(ROOT + path).convert("RGBA")
    im = im.crop(im.getbbox())
    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    pic.alpha_composite(im, (cx - im.width // 2, bottom - im.height))


def title(pic, width, cx, top):
    logo = Image.open(OUT + "logo.png").convert("RGBA")
    logo = logo.resize((width, logo.height * width // logo.width), Image.LANCZOS)
    pic.alpha_composite(logo, (cx - width // 2, top))


portrait = hill(4, 600, 900, 360, 180)
stand(portrait, "/art/ellwynn/fullbody-closed.png", 2, 420, 860)
stand(portrait, "/art/lava/robodragon.png", 3, 190, 870)
title(portrait, 560, 300, 24)
portrait.convert("RGB").save(OUT + "portrait.png")

wide = hill(3, 920, 430, 260, 330)
stand(wide, "/art/lava/robodragon.png", 2, 610, 410)
stand(wide, "/art/ellwynn/fullbody-closed.png", 1, 780, 405)
title(wide, 520, 300, 20)
wide.convert("RGB").save(OUT + "wide.png")

hero = hill(4, 1920, 620, 0, 400)
for name, scale, cx, bottom in [("/art/ellwynn/fullbody-closed.png", 2, 1080, 590),
        ("/art/lava/robodragon.png", 3, 1340, 590), ("/art/heroes/bunny.png", 2, 1560, 585),
        ("/art/heroes/owl.png", 2, 1740, 585)]:
    stand(hero, name, scale, cx, bottom)
hero.convert("RGB").save(OUT + "hero.png")

Image.open(ROOT + "/art/icon/icon.png").convert("RGBA").resize((256, 256), Image.LANCZOS).save(OUT + "icon.png")
