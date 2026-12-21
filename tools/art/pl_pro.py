"""PixelLab Pro (generate-image-v2) client. Subscription generations only.
usage: python3 pl_pro.py out_prefix W H "description" [--bg] [--ref path:usage]... [--style path] [--seed N]
"""
import sys, os, json, base64, time, urllib.request, argparse
from PIL import Image
API = "https://api.pixellab.ai/v2"
KEY = os.environ["PIXELLAB_API_KEY"]
def req(method, path, body=None):
    import urllib.error
    for k in range(40):
        try:
            return _req(method, path, body)
        except urllib.error.HTTPError as e:
            if e.code not in (429, 502, 503, 504): raise
            time.sleep(15 + 5 * k)
    raise SystemExit("gave up")
def _req(method, path, body=None):
    r = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
    with urllib.request.urlopen(r, timeout=120) as f:
        return json.loads(f.read())
def img(path):
    im = Image.open(path)
    return {"image": {"type": "base64", "base64": base64.b64encode(open(path, "rb").read()).decode()},
            "size": {"width": im.width, "height": im.height}}
ap = argparse.ArgumentParser()
ap.add_argument("out"); ap.add_argument("w", type=int); ap.add_argument("h", type=int); ap.add_argument("desc")
ap.add_argument("--bg", action="store_true", help="opaque scene")
ap.add_argument("--ref", action="append", default=[])
ap.add_argument("--style"); ap.add_argument("--style-palette-only", action="store_true")
ap.add_argument("--seed", type=int)
ap.add_argument("--palette")
a = ap.parse_args()
body = {"description": a.desc, "image_size": {"width": a.w, "height": a.h}, "no_background": not a.bg}
if a.seed is not None: body["seed"] = a.seed
if a.ref:
    body["reference_images"] = []
    for r in a.ref:
        p, u = r.split(":", 1); d = img(p); d["usage_description"] = u; body["reference_images"].append(d)
if a.style:
    body["style_image"] = img(a.style)
if a.palette:
    cols = [l.strip() for l in open(a.palette) if l.strip()]
    body["target_palette"] = {"colors": ["#" + c.lstrip("#") for c in cols]}
job = req("POST", "/generate-image-v2", body)
jid = job.get("background_job_id") or job.get("job_id") or job.get("id")
print("job", jid, {k: v for k, v in job.items() if k not in ("data",)}, flush=True)
while True:
    time.sleep(8)
    s = req("GET", "/background-jobs/" + jid)
    st = s.get("status")
    if st in ("completed", "failed", "error", "cancelled"): break
if st != "completed":
    print("FAILED", json.dumps(s)[:800]); sys.exit(1)
json.dump({k: v for k, v in s.items() if k != "last_response"}, open(a.out + ".job.json", "w"), default=str)
res = s.get("last_response") or s.get("result") or {}
ims = res.get("images") or ([res["image"]] if "image" in res else [])
for i, im in enumerate(ims):
    b = im["base64"] if isinstance(im, dict) else im
    open(f"{a.out}-{i}.png", "wb").write(base64.b64decode(b))
    print("saved", f"{a.out}-{i}.png")
if not ims: print("no images; keys", list(s.keys()), list(res.keys()) if isinstance(res, dict) else type(res))
