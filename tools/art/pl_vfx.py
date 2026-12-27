"""PixelLab VFX artist (/v2/vfx). Lite costs 1 generation for a new effect up to 128 px.
usage: python3 pl_vfx.py OUT_DIR NAME "description" [--sprite path [--frames N]] [--pro]
       [--effect ID --conversation-file F]   (a change of a saved effect)
Writes OUT_DIR/NAME.png (strip), NAME.json (frames, pivot), NAME.gif and NAME.result.json.
"""
import argparse, base64, json, os, sys, time, urllib.error, urllib.request

API = "https://api.pixellab.ai/v2"
KEY = os.environ["PIXELLAB_API_KEY"]


def req(method, path, body=None):
    for k in range(40):
        try:
            r = urllib.request.Request(API + path, method=method,
                    data=json.dumps(body).encode() if body is not None else None,
                    headers={"Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
            with urllib.request.urlopen(r, timeout=120) as f:
                return json.loads(f.read())
        except urllib.error.HTTPError as e:
            if e.code not in (429, 502, 503, 504):
                print(e.read().decode()[:800], file=sys.stderr)
                raise
            time.sleep(15 + 5 * k)
    raise SystemExit("gave up")


def fetch(url, out):
    with urllib.request.urlopen(url, timeout=120) as f:
        open(out, "wb").write(f.read())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out"); ap.add_argument("name"); ap.add_argument("desc")
    ap.add_argument("--sprite"); ap.add_argument("--frames", type=int, default=1)
    ap.add_argument("--pro", action="store_true")
    ap.add_argument("--effect"); ap.add_argument("--conversation-file")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    body = {"description": a.desc, "artist": "pro" if a.pro else "lite", "name": a.name}
    if a.sprite:
        body["sprite"] = {"type": "base64", "base64": base64.b64encode(open(a.sprite, "rb").read()).decode()}
        body["sprite_frames"] = a.frames
    if a.effect:
        body["effect_id"] = a.effect
        if a.conversation_file:
            body["conversation"] = open(a.conversation_file).read()
    job = req("POST", "/vfx", body)
    jid = job.get("background_job_id") or job.get("id")
    print(a.name, "job", jid, "quote", job.get("quoted_generations"), flush=True)
    while True:
        time.sleep(8)
        s = req("GET", "/background-jobs/" + jid)
        if s.get("status") in ("completed", "failed", "error", "cancelled"):
            break
    if s.get("status") != "completed":
        print("FAILED", a.name, json.dumps(s)[:800]); sys.exit(1)
    res = s.get("last_response") or {}
    json.dump(res, open(os.path.join(a.out, a.name + ".result.json"), "w"), indent=1, default=str)
    if res.get("conversation"):
        open(os.path.join(a.out, a.name + ".conversation.txt"), "w").write(res["conversation"])
    files = res.get("files") or {}
    items = files.items() if isinstance(files, dict) else [(f.get("name"), f.get("url")) for f in files]
    for fname, url in items:
        if isinstance(url, dict):
            url = url.get("url")
        ext = os.path.splitext(fname)[1]
        if fname.endswith("-normals.png") or fname.endswith(".zip"):
            continue
        fetch(url, os.path.join(a.out, a.name + ext))
    print(a.name, "done", res.get("canvas"), res.get("frames"), res.get("fps"), res.get("anchor"),
          "|", (res.get("message") or "")[:200], flush=True)


main()
