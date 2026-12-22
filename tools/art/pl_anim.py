"""PixelLab animate-with-text-v3 client for fighter reaction strips.
usage: python3 tools/art/pl_anim.py sprite.png out_prefix "action" [--frames 8] [--canvas N] [--seed N]

The sprite is centred on a square canvas (feet kept on the bottom margin) so
the motion has room; frames come back as out_prefix-00.png ... and a
out_prefix-canvas.json with the padding used, so tools/art/anim_strip.py can
crop every frame back onto the sprite's own grid.
"""
import sys, os, json, base64, time, io, argparse, urllib.request, urllib.error
from PIL import Image
API = "https://api.pixellab.ai/v2"
KEY = os.environ["PIXELLAB_API_KEY"]


def req(method, path, body=None):
    for k in range(40):
        try:
            r = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
                headers={"Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
            with urllib.request.urlopen(r, timeout=180) as f:
                return json.loads(f.read())
        except urllib.error.HTTPError as e:
            if e.code not in (429, 502, 503, 504):
                print("HTTP", e.code, e.read()[:600]); raise
            time.sleep(15 + 5 * k)
    raise SystemExit("gave up")


def b64(im):
    buf = io.BytesIO(); im.save(buf, "PNG")
    return {"type": "base64", "base64": base64.b64encode(buf.getvalue()).decode()}


ap = argparse.ArgumentParser()
ap.add_argument("sprite"); ap.add_argument("out"); ap.add_argument("action")
ap.add_argument("--frames", type=int, default=8)
ap.add_argument("--canvas", type=int, default=0)
ap.add_argument("--seed", type=int, default=0)
ap.add_argument("--foot", type=int, default=8, help="empty rows under the feet")
ap.add_argument("--loop", action="store_true", help="last frame = the still sprite, so it ends where it began")
a = ap.parse_args()
sp = Image.open(a.sprite).convert("RGBA")
w, h = sp.size
limit = int((524288 / a.frames) ** 0.5)
n = a.canvas or min(256, limit, max(w, h) + 56)
n = min(n, 256, limit)
if w > n or h + a.foot > n:
    raise SystemExit(f"sprite {w}x{h} does not fit canvas {n}")
ox, oy = (n - w) // 2, n - h - a.foot
cv = Image.new("RGBA", (n, n), (0, 0, 0, 0)); cv.paste(sp, (ox, oy))
cv.save(a.out + "-first.png")
body = {"first_frame": b64(cv), "action": a.action, "frame_count": a.frames, "no_background": True}
if a.seed: body["seed"] = a.seed
if a.loop: body["last_frame"] = b64(cv)
job = req("POST", "/animate-with-text-v3", body)
jid = job.get("background_job_id") or job.get("job_id") or job.get("id")
print("job", jid, flush=True)
while True:
    time.sleep(6)
    s = req("GET", "/background-jobs/" + jid)
    st = s.get("status")
    if st in ("completed", "failed", "error", "cancelled"):
        break
if st != "completed":
    print("FAILED", json.dumps(s)[:800]); sys.exit(1)
res = s.get("last_response") or {}
ims = res.get("images") or []
for i, im in enumerate(ims):
    b = im["base64"] if isinstance(im, dict) else im
    open(f"{a.out}-{i:02d}.png", "wb").write(base64.b64decode(b))
json.dump({"canvas": n, "ox": ox, "oy": oy, "w": w, "h": h, "frames": len(ims), "action": a.action,
           "usage": {k: v for k, v in s.items() if k in ("usage", "cost", "generations_used")}},
          open(a.out + "-canvas.json", "w"))
print("frames", len(ims))
