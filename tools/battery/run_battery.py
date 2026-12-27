"""Runs the whole test battery, in parallel, and writes one summary.

    python3 -I tools/battery/run_battery.py                 # everything
    python3 -I tools/battery/run_battery.py --suite play --levels 1,2
    python3 -I tools/battery/run_battery.py --suite quick   # unit + art + checks + Level 1 play
    python3 -I tools/battery/run_battery.py --suite profile # optional, requires a display
    python3 -I tools/battery/run_battery.py --list

Suites (combine with commas):
  unit     tests/run_tests.gd (every tests/**/test_*.gd: logic, ramps, fight
           bots, shop, save) plus the Python reference and contract checks.
  art      tools/battery/art_check.py (pixel grid, soft edges, dust, missing
           art files) against tools/battery/art_baseline.json.
  checks   every scene check in tools/*_check, touch_check, profile_touch,
           voice probes and production recordings. The Markdown report
           includes the pending phone and tablet listening checks.
  play     tools/battery/playthrough.tscn: all five worlds at each Level in
           --levels, in each of --modes (right, mixed, lose).
  all      unit, art, checks, play (the default).
  quick    unit, art, checks, and play at Level 1 only.

Each Godot run gets its own user:// folder (XDG_DATA_HOME), seeded with a
named child so the first-run create screen does not open. A run fails on a
non-zero exit, a timeout, or any "SCRIPT ERROR" / "ERROR:" line it prints
(engine noise from missing audio and GPU in the cloud is ignored).
Results: tools/battery/out/summary.md and one log per run.
Needs Godot 4.7 on PATH (or $GODOT); xvfb-run is used when present.
"""
import argparse
import concurrent.futures as cf
import json
import os
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools", "battery", "out")
GODOT = os.environ.get("GODOT", "godot")
APP_DIR = "acorn-math"

CHECK_SCENES = [
    "tests/fight/weapon_smoke.tscn",
    "tests/fight/impact_smoke.tscn",
    "tools/billing_check/billing_check.tscn",
    "tools/book_check/book_check.tscn",
    "tools/boss_flow_check/boss_flow_check.tscn",
    "tools/debug_check/debug_check.tscn",
    "tools/deck_check/deck_check.tscn",
    "tools/dice_check/dice_check.tscn",
    "tools/energy_check/energy_check.tscn",
    "tools/first_turn_check/first_turn_check.tscn",
    "tools/level2_check/level2_check.tscn",
    "tools/level_resume_check/level_resume_check.tscn",
    "tools/menu_check/leave_confirm_check.tscn",
    "tools/menu_check/menu_level_check.tscn",
    "tools/pad_check/pad_check.tscn",
    "tools/profile_touch/profile_touch.tscn",
    "tools/reward_check/reward_check.tscn",
    "tools/touch_check/touch_check.tscn",
    "tools/voice_check/answer_probe.tscn",
    "tools/voice_check/entrance_probe.tscn",
    "tools/voice_check/pip_probe.tscn",
]
# scenes that make their own first-run state (no seeded child)
FRESH_SCENES = {"tools/pad_check/pad_check.tscn", "tools/deck_check/deck_check.tscn", "tools/profile_touch/profile_touch.tscn", "tools/first_turn_check/first_turn_check.tscn"}

# printed by the engine in a cloud container with no sound card, GPU or speech
# voice ("synth"), or at exit by every Godot run; not bugs in the game
NOISE = (
    "ALSA", "PulseAudio", "audio driver", "AudioDriver", "XOpenIM", "Xlib",
    "resources still in use at exit", "ObjectDB instances were leaked",
    "Your video card drivers", "GLES3", "OpenGL", "Vulkan", "at: ",
    'Parameter "synth" is null',
)

ROSTER = {
    "schema": "family.profiles", "v": 1, "active": "p_0000000b0a7e",
    "profiles": [{"id": "p_0000000b0a7e", "nickname": "Robin", "picture": "fox",
                  "guest": False, "created": 1797800000, "child": None}],
    "pin": None, "fresh": False,
}


def job_dir(name, seed_child):
    d = os.path.join(OUT, "data", name)
    shutil.rmtree(d, ignore_errors=True)
    # project.godot: on a PC user:// is <data home>/acorn-math (custom user dir)
    app = os.path.join(d, APP_DIR)
    os.makedirs(app, exist_ok=True)
    if seed_child:
        with open(os.path.join(app, "profiles.json"), "w") as fh:
            json.dump(ROSTER, fh)
    return d


def godot_cmd(scene_or_script, args=(), window=False, script=False):
    cmd = [GODOT, "--path", ROOT]
    if window and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 1340x800x24"] + cmd + [
            "--rendering-driver", "opengl3", "--resolution", "1340x800", "--audio-driver", "Dummy"]
    else:
        cmd += ["--headless"]
        if window:
            cmd += ["--resolution", "1340x800"]
    cmd += ["--script", scene_or_script] if script else [scene_or_script]
    if args:
        cmd += ["--"] + list(args)
    return cmd


def run(name, cmd, timeout, env_extra=None, seed_child=True, cwd=ROOT):
    env = dict(os.environ)
    env.pop("TEST_FILTER", None)
    if cmd[0] in (GODOT, "xvfb-run"):
        data_dir = job_dir(name, seed_child)
        env["XDG_DATA_HOME"] = data_dir
        if os.name == "nt":
            # Without these every parallel run shares the player's real saves.
            env.update(APPDATA=data_dir, LOCALAPPDATA=data_dir)
    env.update(env_extra or {})
    log_path = os.path.join(OUT, "logs", name + ".log")
    t0 = time.time()
    try:
        p = subprocess.run(cmd, cwd=cwd, env=env, stdin=subprocess.DEVNULL,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        out = p.stdout.decode("utf-8", "replace")
        code = p.returncode
    except subprocess.TimeoutExpired as e:
        out = (e.stdout or b"").decode("utf-8", "replace") + "\nBATTERY TIMEOUT after %d s\n" % timeout
        code = -1
    secs = time.time() - t0
    with open(log_path, "w", encoding="utf-8") as fh:
        fh.write(" ".join(cmd) + "\n\n" + out)
    errors = []
    for line in out.splitlines():
        s = line.strip()
        if (s.startswith("SCRIPT ERROR") or s.startswith("ERROR:")) and not any(n in s for n in NOISE):
            errors.append(s)
    fails = [l.strip() for l in out.splitlines() if l.startswith("FAIL") or "BATTERY TIMEOUT" in l]
    warns = [l.strip() for l in out.splitlines() if l.startswith("WARN")]
    ok = code == 0 and not errors and not fails
    return {"name": name, "ok": ok, "code": code, "secs": secs, "errors": errors[:20],
            "fails": fails[:30], "warns": warns[:30], "log": os.path.relpath(log_path, ROOT)}


def plan(suites, levels, modes):
    jobs = []
    if "profile" in suites:
        # Opt in separately. A headless renderer cannot measure drawing.
        jobs.append(("profile", [GODOT, "--path", ROOT, "--rendering-driver", "opengl3",
                     "--resolution", "1340x800", "--audio-driver", "Dummy", "--disable-vsync",
                     "res://tools/energy_check/profile.tscn", "--", "--seed=2", "--mobile-pacing"],
                     120, None, True))
    if "unit" in suites:
        jobs.append(("unit-godot", godot_cmd("tests/run_tests.gd", script=True), 1800, {"FUZZ_COUNT": "20000"}, True))
        jobs.append(("unit-python-ref", [sys.executable, "-I", "tools/ref/test_ref.py"], 600, None, True))
        if os.name != "nt":
            jobs.append(("unit-deck-installer", [sys.executable, "-I", "tools/desktop/steam-deck/test_install.py"],
                         120, None, True))
        jobs.append(("unit-contract", [sys.executable, "-I", "tools/contract/check.py"], 600, None, True))
    if "art" in suites:
        jobs.append(("art", [sys.executable, "-I", "tools/battery/art_check.py", "--report",
                             os.path.join(OUT, "art-report.md")], 900, None, True))
    if "checks" in suites:
        jobs.append(("check-free-lava", godot_cmd("res://tools/boss_flow_check/boss_flow_check.tscn",
                     ["--free-only", "--seed=1"]), 900, None, True))
        jobs.append(("check-recordings", [sys.executable, "-I", "tools/voice/check_lines.py",
                                           "--production"], 120, None, False))
        for sc in CHECK_SCENES:
            name = "check-" + os.path.splitext(os.path.basename(sc))[0]
            args = ["--mobile-pacing"] if name in ("check-energy_check", "check-deck_check") else []
            # Keep real-time call timing independent of Xvfb rendering and shader startup.
            window = name != "check-entrance_probe"
            jobs.append((name, godot_cmd("res://" + sc, args, window=window), 900, None, sc not in FRESH_SCENES))
        if shutil.which("xdotool") and shutil.which("xvfb-run"):
            # real clicks, the way Steam sends a finger on a Deck
            jobs.append(("check-deck_touch", godot_cmd("res://tools/deck_check/deck_check.tscn",
                         ["--part=touch"], window=True), 900, None, False))
    if "play" in suites:
        for lv in levels:
            for m in modes:
                jobs.append(("play-L%d-%s" % (lv, m), godot_cmd("res://tools/battery/playthrough.tscn",
                    ["--worlds=0,1,2,3,4", "--levels=%d" % lv, "--mode=" + m, "--speed=30", "--seed=%d" % lv]),
                    2700, None, True))
    return jobs


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--suite", default="all")
    ap.add_argument("--levels", default="1,2,3,4,5,6,7,8,9,10")
    ap.add_argument("--modes", default="right,mixed,lose")
    ap.add_argument("--jobs", type=int, default=max(2, (os.cpu_count() or 2) * 2))
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args(argv)
    suites = set()
    for s in a.suite.split(","):
        suites |= {"all": {"unit", "art", "checks", "play"}, "quick": {"unit", "art", "checks", "play"}}.get(s, {s})
    levels = [int(x) for x in a.levels.split(",")]
    if a.suite == "quick":
        levels = [1]
    modes = a.modes.split(",")
    jobs = plan(suites, levels, modes)
    if a.list:
        for j in jobs:
            print(j[0], " ".join(j[1]))
        return 0
    os.makedirs(os.path.join(OUT, "logs"), exist_ok=True)
    print("battery: %d runs, %d at a time" % (len(jobs), a.jobs), flush=True)
    results = []
    # the long runs first, so the pool stays busy to the end
    jobs.sort(key=lambda j: -j[2])
    with cf.ThreadPoolExecutor(max_workers=a.jobs) as ex:
        futs = {ex.submit(run, n, c, t, e, s): n for n, c, t, e, s in jobs}
        for f in cf.as_completed(futs):
            r = f.result()
            results.append(r)
            print("%s %-34s %6.0f s%s" % ("ok  " if r["ok"] else "FAIL", r["name"], r["secs"],
                  "" if r["ok"] else "  (%s)" % r["log"]), flush=True)
    results.sort(key=lambda r: r["name"])
    write_summary(results)
    bad = [r for r in results if not r["ok"]]
    print("battery: %d runs, %d failed. Summary: %s" % (len(results), len(bad),
          os.path.relpath(os.path.join(OUT, "summary.md"), ROOT)))
    return 1 if bad else 0


def write_summary(results):
    with open(os.path.join(OUT, "summary.md"), "w", encoding="utf-8") as fh:
        bad = [r for r in results if not r["ok"]]
        fh.write("# Test battery: %s\n\n" % ("PASS" if not bad else "%d of %d runs FAILED" % (len(bad), len(results))))
        fh.write("| Run | Result | Seconds | Log |\n|---|---|---|---|\n")
        for r in results:
            fh.write("| %s | %s | %.0f | %s |\n" % (r["name"], "pass" if r["ok"] else "**FAIL**", r["secs"], r["log"]))
        for r in results:
            if r["ok"] and not r["warns"]:
                continue
            fh.write("\n## %s\n\n" % r["name"])
            if not r["ok"]:
                fh.write("Exit code %s.\n\n" % r["code"])
            for l in r["fails"] + r["errors"] + r["warns"]:
                fh.write("    %s\n" % l)
        if any(r["name"].startswith("check-") for r in results):
            # Only the automated checks above contribute to the exit code.
            with open(os.path.join(ROOT, "docs", "device-audio-checks.md"), encoding="utf-8") as checklist:
                fh.write("\n" + checklist.read())
    with open(os.path.join(OUT, "summary.json"), "w") as fh:
        json.dump(results, fh, indent=1)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
