"""Full-body hero + weapon clips (2026-12-21, Terrence: an attack and a hit
reaction for every hero with every weapon, from a key pose of the hero
gripping that weapon; see docs/character-art.md "Hero clips").

  python3 tools/art/hero_clips.py key  HERO WEAPON OUTDIR [--size 160]
      PixelLab Pro key pose, refs = the hero sprite and the weapon art
  python3 tools/art/hero_clips.py anim KEY.png OUTPREFIX WEAPON attack|hit
      animate-with-text-v3, 8 frames, ends on the key pose
  python3 tools/art/hero_clips.py build HERO WEAPON KEY.png ATTACKPREFIX HITPREFIX
      cleans both strips onto the hero + weapon palette, crops them on one
      grid into art/heroes/clips/<hero>/<weapon>/ and records the anchor in
      content/hero_swings.json
"""
import sys, os, json, subprocess
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TOOLS = os.path.join(ROOT, "tools", "art")

NAMES = {
    "robodragon": "little robot dragon", "elf_mage": "young mage", "slime_knight": "slime knight in armour",
    "space_cat": "space cat in a space suit", "templar": "templar knight", "gryphon": "gryphon",
    "fawn": "fawn", "viking": "viking", "phoenix": "phoenix", "eagle": "eagle",
}
WEAPON_ART = {
    "basic_shield": "art/weapons/shield.png", "acorn_shield": "art/weapons/acorn_shield.png",
    "sword": "art/weapons/sword.png", "bow": "art/weapons/bow.png", "warhammer": "art/weapons/warhammer.png",
    "frost_wand": "art/weapons/frost_wand.png", "magic_staff": "art/weapons/magic_staff.png",
    "boomerang": "art/weapons/boomerang.png",
}
POSE = {
    "basic_shield": "holding this round studded shield on the front arm, raised in front of the body",
    "acorn_shield": "holding this golden acorn shield on the front arm, raised in front of the body",
    "sword": "holding this steel sword with a golden crossguard in both hands, sword held up in front, knees bent",
    "bow": "holding this wooden longbow upright in the front hand, bow arm forward",
    "warhammer": "holding this heavy stone warhammer in both hands, hammer head up, knees bent",
    "frost_wand": "holding this ice crystal wand in the front hand, pointed forward",
    "magic_staff": "holding this tall wooden magic staff with a purple crystal upright in the front hand",
    "boomerang": "holding this red striped wooden boomerang in the front hand, ready to throw",
}
ATTACK = {
    "basic_shield": "full body shield bash: crouch low behind the shield, then jump forward and slam the shield hard toward the right with the whole body behind it, then hop back to the ready stance",
    "acorn_shield": "full body shield bash: crouch low behind the shield, then jump forward and slam the shield hard toward the right with the whole body behind it, then hop back to the ready stance",
    "sword": "full body sword attack: wind up by lifting the sword high over the head and leaning back, step forward with the front foot, swing the sword down hard in a big overhead arc, follow through low with the body leaning in, then pull back to the ready stance",
    "bow": "full body bow shot: pull the string back to the cheek, lean back and aim to the right, release the arrow so it flies off to the right, the bow arm recoils, then return to the ready stance holding the bow",
    "warhammer": "full body hammer smash: heave the warhammer up over the head leaning back, step forward and slam it down hard in a big arc in front, the body follows through low, then lift it back to the ready stance",
    "frost_wand": "full body spell cast: holding the wand the whole time, pull it back beside the head, then lunge forward and point it hard toward the right with the whole body leaning in, then return to the ready stance",
    "magic_staff": "full body spell cast: lift the staff high overhead, then sweep it forward and point the crystal toward the right, leaning in, then plant it upright again in the ready stance",
    "boomerang": "full body throw: wind up pulling the boomerang back behind the head, step forward and fling it hard toward the right so it leaves the hand, then catch it again and return to the ready stance",
}
TAIL = "; the whole body moves (legs, body, head, both arms), not just the arm; same character, same weapon, side view facing right"
HIT = ("getting hit: a heavy blow lands on the chest from the right, the hero flinches and is knocked back a step, "
       "eyes squeezed shut, mouth open in pain, the weapon arm drops low, then recovers back into the ready stance "
       "holding the weapon; the whole body reacts, same character, same weapon, side view facing right, "
       "no impact burst, no stars, no glow or flash effects")


def hero_art(hero):
    """The shop sprite whose art file is named HERO (content/store.json)."""
    for it in json.load(open(os.path.join(ROOT, "content/store.json")))["items"]:
        if it.get("kind") == "hero" and it["art"].rsplit("/", 1)[-1] == hero + ".png":
            return os.path.join(ROOT, it["art"].replace("res://", ""))
    raise SystemExit(f"no shop hero drawn as {hero}.png")


def key(hero, weapon, out, size=160):
    name = NAMES.get(hero, hero.replace("_", " "))
    desc = (f"the same chibi {name} hero {POSE[weapon]}, ready fighting stance, full body side view facing right, "
            "same colours and markings as the reference character, muted warm colours, textured shading, "
            "clean 1-pixel dark outline, soft cel shading lit from top left, kids game sprite")
    os.makedirs(out, exist_ok=True)
    subprocess.run([sys.executable, os.path.join(TOOLS, "pl_pro.py"), os.path.join(out, f"{hero}-{weapon}"), str(size), str(size), desc,
                    "--ref", hero_art(hero) + ":the same character, same colours and markings",
                    "--ref", os.path.join(ROOT, WEAPON_ART[weapon]) + ":this exact weapon in the hands"], check=True)


def anim(keyp, out, weapon, kind, seed=0):
    action = (ATTACK[weapon] + TAIL + ", the weapon stays in the hands, no arrows or projectiles, no glow or flash effects") if kind == "attack" else HIT
    cmd = [sys.executable, os.path.join(TOOLS, "pl_anim.py"), keyp, out, action, "--frames", "8", "--loop"]
    if seed:
        cmd += ["--seed", str(seed)]
    subprocess.run(cmd, check=True)


def palette(paths):
    cols = set()
    for p in paths:
        a = np.array(Image.open(p).convert("RGBA"))
        for c in a[a[..., 3] > 127][:, :3]:
            cols.add(tuple(int(v) for v in c))
    return np.array(sorted(cols), dtype=np.int32)


FAR = 48  # rgb distance from the palette that counts as an effect, not the hero


WHITE_MAX = 8  # set per hero in build()


def snap(a, pal, keep_detached):
    """Alpha 0/255, every colour onto the hero+weapon palette; on a hit, drop
    the pieces not joined to the body (impact bursts, stars)."""
    a = a.copy()
    on = a[..., 3] > 127
    if not keep_detached:
        # impact bursts and stars come in colours the hero and weapon don't
        # have: drop pixels far from the palette, then all but the body
        px = a[..., :3].astype(np.int32).reshape(-1, 3)
        d = np.sqrt(((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1).min(1)).reshape(on.shape)
        on &= d < FAR
        # white flashes: bright blobs bigger than any white patch the hero has
        bright = on & (a[..., :3].min(-1) > 232)
        lab, n = ndimage.label(bright)
        if n:
            sizes = ndimage.sum(bright, lab, range(1, n + 1))
            for i, sz in enumerate(sizes):
                if sz > WHITE_MAX:
                    on &= lab != i + 1
        on = ndimage.binary_opening(on, iterations=1) | (on & ndimage.binary_erosion(on))
        on = on | (a[..., 3] > 127) & ndimage.binary_dilation(on) & (d < FAR)
    a[..., 3] = np.where(on, 255, 0)
    if not keep_detached:
        lab, n = ndimage.label(on)
        if n > 1:
            sizes = ndimage.sum(on, lab, range(1, n + 1))
            big = 1 + int(np.argmax(sizes))
            on = lab == big
            a[~on] = 0
    px = a[on][:, :3].astype(np.int32)
    d = ((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    a[on, :3] = pal[d.argmin(1)].astype(np.uint8)
    return a


def build(hero, weapon, keyp, att, hit):
    pal = palette([hero_art(hero), os.path.join(ROOT, WEAPON_ART[weapon])])
    # a few light tones for swing smears
    global WHITE_MAX
    h0 = np.array(Image.open(hero_art(hero)).convert("RGBA"))
    hb = (h0[..., 3] > 0) & (h0[..., :3].min(-1) > 232)
    lab, n = ndimage.label(hb)
    WHITE_MAX = max(8, int(max(ndimage.sum(hb, lab, range(1, n + 1)), default=0) * 1.5))
    smear = np.concatenate([pal, np.array([[255, 255, 255], [250, 240, 200]], dtype=np.int32)])
    clips = {}
    for kind, pre in (("attack", att), ("hit", hit)):
        fr = [np.array(Image.open(f"{pre}-{i:02d}.png").convert("RGBA")) for i in range(8)]
        clips[kind] = [snap(f, smear if kind == "attack" else pal, kind == "attack") for f in fr]
        # a frame the clean-up ate (PixelLab tinted the whole body for a
        # flash) would make the hero vanish: hold the frame before instead
        full = int((clips["attack"][0][..., 3] > 0).sum())
        for i, c in enumerate(clips[kind]):
            if int((c[..., 3] > 0).sum()) < full * 0.6:
                clips[kind][i] = clips[kind][i - 1] if i > 0 else clips["attack"][0]
                print(f"  {kind} {i:02d}: too little left after clean-up, held the frame before")
    # no 1-4 pixel islands of dust (tools/battery/art_check.py "dust")
    for fr in clips.values():
        for f in fr:
            lab, n = ndimage.label(f[..., 3] > 0)
            if n:
                sizes = ndimage.sum(f[..., 3] > 0, lab, range(1, n + 1))
                small = np.isin(lab, [i + 1 for i, sz in enumerate(sizes) if sz <= 4])
                f[small] = 0
    allf = clips["attack"] + clips["hit"]
    h, w = allf[0].shape[:2]
    ys, xs = np.nonzero(np.any([f[..., 3] > 0 for f in allf], axis=0))
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    out = os.path.join(ROOT, "art/heroes/clips", hero, weapon)
    os.makedirs(out, exist_ok=True)
    for kind, fr in clips.items():
        for i, f in enumerate(fr):
            Image.fromarray(f[y0:y1, x0:x1]).save(os.path.join(out, f"{kind}_{i:02d}.png"))
    # anchor: feet line and the middle of the feet in the ready frame
    f0 = clips["attack"][0][y0:y1, x0:x1, 3] > 0
    rows = np.nonzero(f0.any(1))[0]
    bottom = int(rows.max()) + 1
    fx = np.nonzero(f0[bottom - 6:bottom].any(0))[0]
    anchor = [int(round((fx.min() + fx.max()) / 2)), bottom]
    s = np.array(Image.open(hero_art(hero)).convert("RGBA"))[..., 3] > 0
    hb = int(np.nonzero(s.any(1))[0].max()) + 1
    hx = np.nonzero(s[hb - 6:hb].any(0))[0]
    body_x = int(round((hx.min() + hx.max()) / 2))
    jp = os.path.join(ROOT, "content/hero_swings.json")
    d = json.load(open(jp))
    d.setdefault("swings", {}).setdefault(hero, {})[weapon] = {
        "dir": f"res://art/heroes/clips/{hero}/{weapon}/", "attack": {"frames": 8, "fps": 16},
        "hit": {"frames": 8, "fps": 14}, "anchor": anchor, "body_x": body_x}
    json.dump(d, open(jp, "w"), indent=1)
    print("built", hero, weapon, "size", x1 - x0, y1 - y0, "anchor", anchor, "body_x", body_x)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "key":
        key(sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[6]) if len(sys.argv) > 6 else 160)
    elif cmd == "anim":
        anim(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5], int(sys.argv[6]) if len(sys.argv) > 6 else 0)
    elif cmd == "build":
        build(*sys.argv[2:7])
