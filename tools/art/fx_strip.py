"""Turn PixelLab VFX results (pl_vfx.py: NAME.png sheet + NAME.json frames) into
game strips: one row of square frames, alpha 0/255, empty frames dropped.
usage: python3 fx_strip.py RAW_DIR OUT_DIR [--sheet SHEET.png]
RAW_DIR/<group>/<name>.png -> OUT_DIR/<group>/<name>.png, and content/fight_fx.json
gets each strip's frame count, size and fps (and "center" from
tools/art/fx_centers.json when the art is not centred on its canvas).
"""
import json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def frames_of(png, meta):
    im = Image.open(png).convert("RGBA")
    m = json.load(open(meta))
    fr = m["frames"]
    if isinstance(fr, dict):
        fr = list(fr.values())
    out, durs = [], []
    for f in fr:
        r = f["frame"]
        c = im.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
        a = c.getchannel("A").point(lambda v: 255 if v > 110 else 0)
        c.putalpha(a)
        out.append(c)
        durs.append(int(f.get("duration", 83)))
    while out and out[-1].getbbox() is None:
        out.pop(); durs.pop()
    while out and out[0].getbbox() is None:
        out.pop(0); durs.pop(0)
    return out, durs


def main():
    raw, dst = sys.argv[1], sys.argv[2]
    sheet = sys.argv[sys.argv.index("--sheet") + 1] if "--sheet" in sys.argv else None
    table_path = os.path.join(ROOT, "content/fight_fx.json")
    table = json.load(open(table_path)) if os.path.exists(table_path) else {"_notes": "", "strips": {}}
    cpath = os.path.join(ROOT, "tools/art/fx_centers.json")
    centers = json.load(open(cpath)) if os.path.exists(cpath) else {}
    rows = []
    for group in sorted(os.listdir(raw)):
        gdir = os.path.join(raw, group)
        if not os.path.isdir(gdir):
            continue
        for fn in sorted(os.listdir(gdir)):
            if not fn.endswith(".png"):
                continue
            name = fn[:-4]
            meta = os.path.join(gdir, name + ".json")
            if not os.path.exists(meta):
                continue
            fr, durs = frames_of(os.path.join(gdir, fn), meta)
            if not fr:
                print("empty", group, name); continue
            w, h = fr[0].size
            strip = Image.new("RGBA", (w * len(fr), h))
            for i, f in enumerate(fr):
                strip.paste(f, (i * w, 0))
            os.makedirs(os.path.join(dst, group), exist_ok=True)
            strip.save(os.path.join(dst, group, fn))
            fps = round(1000.0 / (sum(durs) / len(durs)))
            res = json.load(open(os.path.join(gdir, name + ".result.json"))) if os.path.exists(os.path.join(gdir, name + ".result.json")) else {}
            table["strips"][group + "/" + name] = {"frames": len(fr), "size": [w, h], "fps": fps,
                                                   "loop": bool(res.get("loop", False))}
            anc = res.get("anchor") or {}
            if "x" in anc and [anc["x"], anc["y"]] != [w // 2, h // 2]:
                # the artist's anchor: where the blow lands
                table["strips"][group + "/" + name]["center"] = [int(anc["x"]), int(anc["y"])]
            if group + "/" + name in centers:
                # where the drawing's own centre sits (a heart drawn on its sprite)
                table["strips"][group + "/" + name]["center"] = centers[group + "/" + name]
            rows.append((group + "/" + name, fr))
    json.dump(table, open(table_path, "w"), indent=1, sort_keys=True)
    open(table_path, "a").write("\n")
    if sheet and rows:
        S = 2
        cw = max(f.size[0] for _, fr in rows for f in fr)
        n = max(len(fr) for _, fr in rows)
        out = Image.new("RGBA", ((cw * n + 160) * S, cw * S * len(rows)), (38, 30, 40, 255))
        from PIL import ImageDraw
        d = ImageDraw.Draw(out)
        for r, (name, fr) in enumerate(rows):
            d.text((4, r * cw * S + 6), name, fill=(255, 255, 255, 255))
            for i, f in enumerate(fr):
                bg = Image.new("RGBA", f.size, (38 + 12 * (i % 2), 30, 40, 255)); bg.alpha_composite(f)
                out.paste(bg.resize((f.size[0] * S, f.size[1] * S), Image.NEAREST), (160 * S + i * cw * S, r * cw * S))
        out.save(sheet)


main()
