"""PixelLab edit-images-v2 (edit_with_text) for one big sprite pose.
usage: python3 tools/art/pl_edit.py sprite.png out.png "description" [--pad N]
The sprite is padded by N px (default 24) each side so a pose has room;
the output keeps that canvas (out.png) with out.json giving the padding.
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


ap = argparse.ArgumentParser()
ap.add_argument("sprite"); ap.add_argument("out"); ap.add_argument("desc")
ap.add_argument("--pad", type=int, default=24)
ap.add_argument("--seed", type=int, default=0)
a = ap.parse_args()
sp = Image.open(a.sprite).convert("RGBA")
W, H = sp.width + 2 * a.pad, sp.height + a.pad
W, H = min(W, 512), min(H, 512)
ox, oy = (W - sp.width) // 2, H - sp.height
cv = Image.new("RGBA", (W, H)); cv.paste(sp, (ox, oy))
buf = io.BytesIO(); cv.save(buf, "PNG")
img = {"type": "base64", "base64": base64.b64encode(buf.getvalue()).decode()}
body = {"method": "edit_with_text", "edit_images": [{"image": img, "width": W, "height": H}],
        "image_size": {"width": W, "height": H}, "description": a.desc, "no_background": True}
if a.seed: body["seed"] = a.seed
job = req("POST", "/edit-images-v2", body)
jid = job.get("background_job_id") or job.get("job_id") or job.get("id")
while True:
    time.sleep(6)
    s = req("GET", "/background-jobs/" + jid)
    if s.get("status") in ("completed", "failed", "error", "cancelled"):
        break
if s.get("status") != "completed":
    print("FAILED", json.dumps(s)[:800]); sys.exit(1)
res = s.get("last_response") or {}
ims = res.get("images") or [res.get("image")]
b = ims[0]["base64"] if isinstance(ims[0], dict) else ims[0]
open(a.out, "wb").write(base64.b64decode(b))
json.dump({"ox": ox, "oy": oy, "w": sp.width, "h": sp.height, "canvas": [W, H], "desc": a.desc}, open(a.out[:-4] + ".json", "w"))
print("ok", a.out)
