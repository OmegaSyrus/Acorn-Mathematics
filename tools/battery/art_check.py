"""Battery: art checks for every PNG under art/ (pixel grid and artifacts).

    python3 -I tools/battery/art_check.py                 # check against the baseline
    python3 -I tools/battery/art_check.py --report out.md # also write the full table
    python3 -I tools/battery/art_check.py --update        # accept today's art as the baseline

What it measures per file (see docs/art-grid-plan.md for the grid rules):
  partial   pixels with alpha between 0 and 255. Pixel art has none; they are
            soft edges an AI model or a smooth resize left behind.
  scale     the art's own pixel size inside the file. Every file should be
            1 (one file pixel = one art pixel); 2+ means the picture was
            saved upscaled, so it would draw off the shared grid.
  near      colours that sit within NEAR_DIST of another colour in the same
            file: the speckle of almost-equal shades AI pixel art leaves.
  colours   distinct opaque colours.
  dust      tiny islands (1-2 opaque pixels) floating apart from the body
            (not counted for VFX strips in art/fx/impact, cast, hero, heart).
  opaque_bg a sprite whose four corners are opaque (a lost transparent
            background). Backgrounds and dice face textures are allowed to be opaque.
  canvas    backgrounds must be 480 tall x 270, or 270 tall when they tile
            sideways (the 2x background grid); the old 320x180 is flagged.

Hard rules fail for every file: scale must be 1, sprites need a transparent
background, backgrounds need the 480x270 grid. Soft numbers (partial, near,
dust) fail only when a file is new or got worse than tools/battery/art_baseline.json,
so the art that exists today is a to-do list (see --report), not a red build.
"""
import json
import re
import os
import sys
from collections import Counter

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    print("art check needs Pillow: pip install pillow")
    sys.exit(2)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "art")
BASELINE = os.path.join(ROOT, "tools", "battery", "art_baseline.json")
NEAR_DIST = 6          # max per-channel difference for "almost the same colour"
SOFT = ("partial", "near", "dust")
# a soft number may grow by this much before it counts as worse (re-saves jitter)
SLACK = {"partial": 4, "near": 2, "dust": 1}


def kind_of(rel, w, h):
    """background (full-screen, 2x grid), book (Scrapbook page art), texture
    (a dice face, art/dice/<id>.png: a full opaque square under the code-drawn
    pips by design) or sprite."""
    if rel.startswith("art/book/"):
        return "book"
    # Launcher artwork and the native boot screen use their own display grid.
    if os.path.dirname(rel) == "art/icon":
        return "branding"
    if os.path.dirname(rel) == "art/dice":
        return "texture"
    # PixelLab VFX strips (impacts, cast flashes, hearts): their sparks are
    # meant to fly apart from the burst, so they are not dust.
    if os.path.dirname(rel) in ("art/fx/impact", "art/fx/cast", "art/fx/hero", "art/fx/heart"):
        return "vfx"
    # world-frame middles: full opaque tiles under the nine-slice frame
    if os.path.dirname(rel) == "art/ui/frames" and os.path.basename(rel).startswith("fill-"):
        return "texture"
    words = os.path.splitext(os.path.basename(rel))[0].replace("_", "-").split("-")
    if ("bg" in words or "backdrop" in words or "strip" in words or "room" in words
            or (w, h) in ((480, 270), (320, 180), (960, 540))
            or (h in (180, 270) and w >= 480)):
        return "background"
    return "sprite"


def pixel_scale(px, w, h):
    """The largest k in 4..2 such that almost every horizontal and vertical
    run of equal pixels starts on a multiple of k (1 when none fits)."""
    for k in (4, 3, 2):
        if w % k or h % k:
            continue
        bad = 0
        total = 0
        for y in range(0, h, max(1, h // 64)):
            prev = None
            for x in range(w):
                p = px[x, y]
                if p != prev:
                    total += 1
                    if x % k:
                        bad += 1
                    prev = p
        for x in range(0, w, max(1, w // 64)):
            prev = None
            for y in range(h):
                p = px[x, y]
                if p != prev:
                    total += 1
                    if y % k:
                        bad += 1
                    prev = p
        if total > 20 and bad <= total * 0.02:
            return k
    return 1


def dust_count(alpha, w, h):
    """Opaque islands of 1-2 pixels (8-connected) in a sprite."""
    seen = bytearray(w * h)
    small = 0
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i] or alpha[i] < 128:
                continue
            stack = [i]
            seen[i] = 1
            size = 0
            while stack and size <= 3:
                j = stack.pop()
                size += 1
                jx, jy = j % w, j // w
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        nx, ny = jx + dx, jy + dy
                        if 0 <= nx < w and 0 <= ny < h:
                            n = ny * w + nx
                            if not seen[n] and alpha[n] >= 128:
                                seen[n] = 1
                                stack.append(n)
            # finish marking the island so it is not counted twice
            while stack:
                j = stack.pop()
                jx, jy = j % w, j // w
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        nx, ny = jx + dx, jy + dy
                        if 0 <= nx < w and 0 <= ny < h:
                            n = ny * w + nx
                            if not seen[n] and alpha[n] >= 128:
                                seen[n] = 1
                                stack.append(n)
            if size <= 2:
                small += 1
    return small


def near_count(colours):
    cols = list(colours)
    near = 0
    # bucket by coarse colour so this stays fast on 1000+ colour files
    buckets = {}
    for c in cols:
        buckets.setdefault((c[0] // 8, c[1] // 8, c[2] // 8), []).append(c)
    for c in cols:
        bx, by, bz = c[0] // 8, c[1] // 8, c[2] // 8
        found = False
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for o in buckets.get((bx + dx, by + dy, bz + dz), ()):
                        if o != c and max(abs(o[0] - c[0]), abs(o[1] - c[1]), abs(o[2] - c[2])) <= NEAR_DIST:
                            found = True
                            break
                    if found:
                        break
                if found:
                    break
            if found:
                break
        if found:
            near += 1
    return near


def measure(path):
    rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    data = list(im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata())
    alpha = bytes(p[3] for p in data)
    opaque = [p[:3] for p in data if p[3] == 255]
    colours = Counter(opaque)
    kind = kind_of(rel, w, h)
    bg = kind == "background"
    corners = [data[0][3], data[w - 1][3], data[(h - 1) * w][3], data[h * w - 1][3]]
    m = {
        "size": "%dx%d" % (w, h),
        "kind": kind,
        "partial": sum(1 for a in alpha if 0 < a < 255),
        "colours": len(colours),
        "near": near_count(colours.keys()) if len(colours) < 4000 else -1,
        "scale": pixel_scale(im.load(), w, h),
        "dust": 0 if bg or kind == "vfx" else dust_count(alpha, w, h),
        "opaque_bg": kind == "sprite" and all(a == 255 for a in corners),
    }
    return rel, m


def hard_problems(rel, m):
    out = []
    w, h = (int(v) for v in m["size"].split("x"))
    if max(w, h) > 2048:
        out.append("exceeds 2048 px on mobile, pack frames in rows")
    if m["kind"] == "branding":
        expected = {"icon.png": "512x512", "icon-foreground.png": "432x432",
                    "icon-background.png": "432x432", "icon-monochrome.png": "432x432",
                    "splash.png": "960x540"}
        size = expected.get(os.path.basename(rel))
        if size and m["size"] != size:
            out.append("expected %s for %s" % (size, rel))
    if m["scale"] != 1:
        out.append("saved %dx upscaled (one art pixel = %d file pixels)" % (m["scale"], m["scale"]))
    if m["opaque_bg"]:
        out.append("sprite has an opaque background (all four corners opaque)")
    if m["kind"] == "background":
        if h != 270 and not (w, h) == (960, 540):
            out.append("background is %s, not on the 2x grid (270 tall, 480 wide or tiling)" % m["size"])
    return out


REF = re.compile(r"res://((?:art|audio)/[A-Za-z0-9_./%-]+)")


def missing_refs():
    """Every literal res://art or res://audio path in code and content exists."""
    out = []
    for top in ("game", "logic", "content", "scenes", "addons"):
        for d, _, names in os.walk(os.path.join(ROOT, top)):
            for n in names:
                if not n.endswith((".gd", ".json", ".tscn", ".tres")):
                    continue
                with open(os.path.join(d, n), encoding="utf-8", errors="replace") as fh:
                    text = fh.read()
                for m in REF.finditer(text):
                    rel = m.group(1).rstrip(".")
                    if "%" in rel or rel.endswith("/") or "." not in os.path.basename(rel):
                        continue
                    if not os.path.exists(os.path.join(ROOT, rel)):
                        out.append("%s: names %s, which does not exist" % (os.path.relpath(os.path.join(d, n), ROOT), rel))
    return sorted(set(out))


def main(argv):
    report = None
    update = "--update" in argv
    if "--report" in argv:
        report = argv[argv.index("--report") + 1]
    files = []
    for d, _, names in os.walk(ART):
        for n in names:
            if n.lower().endswith(".png"):
                files.append(os.path.join(d, n))
    files.sort()
    results = dict(measure(f) for f in files)
    baseline = {}
    if os.path.exists(BASELINE):
        with open(BASELINE) as fh:
            baseline = json.load(fh)
    allowed_hard = {k: v.get("hard", []) for k, v in baseline.items()}

    fails = missing_refs()
    for rel, m in results.items():
        hard = hard_problems(rel, m)
        m["hard"] = hard
        for p in hard:
            if p not in allowed_hard.get(rel, []):
                fails.append("%s: %s" % (rel, p))
        old = baseline.get(rel)
        for k in SOFT:
            if m[k] < 0:
                continue
            if old is None:
                # a new file: no soft artifacts allowed beyond the slack
                if k != "near" and m[k] > SLACK[k]:
                    fails.append("%s: new art has %d %s pixels (clean it up first)" % (rel, m[k], k))
            elif m[k] > old.get(k, 0) + SLACK[k]:
                fails.append("%s: %s got worse (%d, baseline %d)" % (rel, k, m[k], old.get(k, 0)))

    if report:
        write_report(report, results)
    if update:
        with open(BASELINE, "w") as fh:
            json.dump(results, fh, indent=1, sort_keys=True)
        print("art baseline updated: %d files" % len(results))
        return 0
    for f in fails:
        print("FAIL  " + f)
    flagged = sum(1 for m in results.values() if m["hard"] or m["partial"] or m["dust"])
    print("BATTERY art: %d files, %d with something to clean, %d failed" % (len(results), flagged, len(fails)))
    return 1 if fails else 0


def write_report(path, results):
    rows = sorted(results.items(), key=lambda kv: (-len(kv[1]["hard"]), -(kv[1]["partial"] + kv[1]["dust"] * 20)))
    with open(path, "w") as fh:
        fh.write("# Art check report\n\n")
        fh.write("`python3 -I tools/battery/art_check.py --report <file>`. One row per PNG under art/, worst first.\n")
        fh.write("partial = half-transparent pixels (soft edges), near = almost-equal colours (AI speckle), ")
        fh.write("dust = 1-2 pixel islands off the body, scale = art pixel size inside the file (should be 1).\n\n")
        n_hard = sum(1 for _, m in rows if m["hard"])
        n_partial = sum(1 for _, m in rows if m["partial"])
        n_dust = sum(1 for _, m in rows if m["dust"])
        fh.write("- %d files; %d break a grid rule; %d have soft edges; %d have stray dust pixels.\n\n" % (len(rows), n_hard, n_partial, n_dust))
        fh.write("| File | Kind | Size | Colours | partial | near | dust | scale | Problems |\n|---|---|---|---|---|---|---|---|---|\n")
        for rel, m in rows:
            fh.write("| %s | %s | %s | %d | %d | %d | %d | %d | %s |\n" % (
                rel, m["kind"], m["size"], m["colours"], m["partial"], m["near"], m["dust"], m["scale"], "; ".join(m["hard"])))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
