"""Build a Play-only Godot export without modifying the private sideload preset.
Usage and product configuration: docs/play-billing.md
"""
import argparse
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from verify_apk import CERT_SHA256, PACKAGE

BILLING = "9.2.1"
VERSION = "4.7.2.stable"


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f"Unexpected Godot template or preset: {old}")
    return text.replace(old, new)


def play_template(source, target, key, endpoint):
    """Package the native plugin only in the temporary Play template."""
    manifest = "src/main/AndroidManifest.xml"
    with zipfile.ZipFile(source) as src, zipfile.ZipFile(target, "w") as dst:
        for name in ("build.gradle", manifest):
            src.getinfo(name)
        for info in src.infolist():
            data = src.read(info)
            if info.filename == "build.gradle":
                data = replace_once(data.decode(), "\ndependencies {",
                    '\ndependencies {\n    implementation "com.android.billingclient:billing:' + BILLING + '"').encode()
            elif info.filename == manifest:
                data = replace_once(data.decode(), "</application>",
                    '<meta-data android:name="org.godotengine.plugin.v2.AcornPlay" '
                    'android:value="com.acorn.billing.AcornPlay" />\n    </application>').encode()
            elif info.filename == "gradle.properties":
                data += b"\norg.gradle.daemon=false\n"
            dst.writestr(info, data)
        for name in ("AcornPlay.java", "Receipt.java", "Verifier.java"):
            code = (HERE / "play" / name).read_text(encoding="utf-8")
            if name == "Receipt.java":
                code = replace_once(code, "@PLAY_LICENSE_KEY@", key)
            elif name == "Verifier.java":
                code = replace_once(code, "@PLAY_VERIFY_URL@", endpoint)
            dst.writestr("src/main/java/com/acorn/billing/" + name, code.encode())


def preset(unsigned):
    cfg = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    cfg = replace_once(cfg, 'custom_features=""', 'custom_features="acorn_play"')
    cfg = replace_once(cfg, "gradle_build/use_gradle_build=false",
                       "gradle_build/use_gradle_build=true\ngradle_build/export_format=1")
    if unsigned:
        cfg = replace_once(cfg, "package/signed=true", "package/signed=false")
    return cfg


def verify(path):
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
        assets = "assetPackInstallTime/assets/"
        if z.testzip():
            raise ValueError("Bad ZIP checksum")
        manifest = z.read("base/manifest/AndroidManifest.xml")
        def contains(value):
            return value.encode() in manifest or value.encode("utf-16-le") in manifest
        for value in ("org.godotengine.plugin.v2.AcornPlay", "com.acorn.billing.AcornPlay",
                      "com.android.vending.BILLING", PACKAGE, BILLING):
            if not contains(value):
                raise ValueError("Missing Android manifest entry: " + value)
        if not any(b"Lcom/acorn/billing/AcornPlay;" in z.read(n) for n in names if n.endswith(".dex")):
            raise ValueError("Missing Play plugin in DEX")
        if b"acorn_play" not in z.read(assets + "project.binary"):
            raise ValueError("Missing restricted Play feature")
        if any(n.startswith(assets + part + "/") for part in ("tools", "tests", "docs", "spec") for n in names):
            raise ValueError("Developer files in Play build")
        for f in (ROOT / "content").rglob("*.json"):
            if json.loads(f.read_bytes()) != json.loads(z.read(assets + f.relative_to(ROOT).as_posix())):
                raise ValueError(f"Stale content: {f.name}")


def build(args):
    godot = os.environ.get("GODOT", "godot")
    if not subprocess.check_output([godot, "--version"], text=True).startswith(VERSION):
        raise ValueError("Use Godot " + VERSION)
    key = "".join(os.getenv("ACORN_PLAY_LICENSE_KEY", "").split())
    endpoint = os.getenv("ACORN_PLAY_VERIFY_URL", "")
    if (not args.unsigned or endpoint) and not re.fullmatch(r"https://[A-Za-z0-9.-]+/verify", endpoint):
        raise ValueError("Set ACORN_PLAY_VERIFY_URL to the HTTPS verification service ending in /verify")
    env = os.environ.copy()
    env["ACORN_PLAY_LICENSE_KEY"] = key
    # Never inherit the sideload signer. A signed build requires explicit Play settings.
    for suffix in ("PATH", "USER", "PASSWORD"):
        var = "GODOT_ANDROID_KEYSTORE_RELEASE_" + suffix
        env.pop(var, None)
        if not args.unsigned:
            env[var] = os.environ["ACORN_PLAY_UPLOAD_" + suffix]
            if not key or not env[var]:
                raise ValueError("Missing Play licensing or upload key settings")
    sdk = Path(env.get("ANDROID_SDK") or env["ANDROID_HOME"]).resolve()
    jdk = Path(env["JAVA_HOME"]).resolve()
    output = args.output.resolve()
    if output.suffix != ".aab" or output.exists():
        raise ValueError("Choose a new .aab path")
    check = [str(jdk / "bin" / "java"), str(HERE / "CheckPlay.java")]
    if not args.unsigned:
        check.append(CERT_SHA256)
    subprocess.run(check, check=True, env=env)
    if sys.platform == "win32":
        installed = Path(os.environ["APPDATA"]) / "Godot"
    elif sys.platform == "darwin":
        raise ValueError("Use Windows or Linux for this build helper")
    else:
        installed = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot"
    templates = args.templates or installed / "export_templates" / VERSION
    with tempfile.TemporaryDirectory(prefix="acorn-") as folder:
        temp = Path(folder)
        game = temp / "game"
        game.mkdir()
        # Only the game's resource directories, no credentials, user data or test scenes.
        for name in ("art", "audio"):
            shutil.copytree(ROOT / name, game / name, ignore=shutil.ignore_patterns("*.import", "__pycache__"))
        (game / "export_presets.cfg").write_text(preset(args.unsigned), encoding="utf-8")
        for var in ("APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            env[var] = str(temp)
        editor = temp / ("Godot" if sys.platform == "win32" else "godot")
        target = editor / "export_templates" / VERSION
        target.mkdir(parents=True)
        play_template(templates / "android_source.zip", target / "android_source.zip", key, endpoint)
        for f in ("android_debug.apk", "android_release.apk"):
            shutil.copyfile(templates / f, target / f)
        (editor / "editor_settings-4.7.tres").write_text(
            '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
            f'export/android/android_sdk_path = "{sdk.as_posix()}"\n'
            f'export/android/java_sdk_path = "{jdk.as_posix()}"\n', encoding="utf-8")
        artifact = temp / ("acorn" + output.suffix)
        def run(*opts):
            result = subprocess.run([godot, "--headless", "--path", str(game), *opts],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
            sys.stdout.buffer.write(result.stdout)
            if result.returncode or b"ERROR:" in result.stdout:
                raise ValueError("Godot reported errors during " + opts[0])
        # On a pristine import Ellwynn's PNG preloads run before image loaders.
        # Warm only the assets, then import and export with the real autoloads.
        project = (ROOT / "project.godot").read_text(encoding="utf-8")
        start, end = project.index("[autoload]"), project.index("[display]")
        warmup = re.sub(r"(?m)^run/main_scene=.*$", "", project[:start] + project[end:])
        (game / "project.godot").write_text(warmup, encoding="utf-8")
        run("--import")
        for name in ("game", "scenes", "logic", "addons", "content"):
            shutil.copytree(ROOT / name, game / name, ignore=shutil.ignore_patterns("*.import", "__pycache__"))
        shutil.copyfile(ROOT / "project.godot", game / "project.godot")
        run("--import")
        run("--install-android-build-template", "--export-release", "Android", str(artifact))
        verify(artifact)
        if not args.unsigned:
            subprocess.run(check + [str(artifact)], check=True, env=env)
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(artifact, output)
        print("Play build verified:", output)
        if args.unsigned:
            print("Unsigned inspection build only. Do not upload.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--templates", type=Path, help="Godot template directory")
    parser.add_argument("--unsigned", action="store_true", help="Inspection only, no signer needed")
    try:
        build(parser.parse_args())
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Play build failed: {exc}")
