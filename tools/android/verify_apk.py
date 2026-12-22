"""Check an Acorn sideload APK against the release manifest and original signer."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
# Public signing certificate, verified on the archived 0.25.0 sideload APK.
CERT_SHA256 = "f51ca04bbc25f722a827422acc745021ffb4dfe4d5348bae46faf4032b8f8783"
PACKAGE = "com.omegasyrus.acornmath"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def android_tools(sdk):
    versions = (sdk / "build-tools").glob("*")
    for folder in sorted(
        (p for p in versions if re.fullmatch(r"\d+\.\d+\.\d+", p.name)),
        key=lambda p: tuple(map(int, p.name.split("."))), reverse=True,
    ):
        aapt = folder / ("aapt.exe" if os.name == "nt" else "aapt")
        signer = folder / ("apksigner.bat" if os.name == "nt" else "apksigner")
        if aapt.is_file() and signer.is_file():
            return aapt, signer
    raise ValueError(f"Install Android SDK build-tools under {sdk}")


def verify_signer(signer, apk):
    certs = subprocess.check_output([signer, "verify", "--print-certs", apk], encoding="utf-8")
    digests = re.findall(r"^(?:signer #\d+|v[\d.]+ signer:) certificate sha-256 digest: ([0-9a-f]+)", certs.lower(), re.M)
    require(set(digests) == {CERT_SHA256}, "Signing certificate differs from earlier Acorn sideload builds")


def verify(apk, sdk, unsigned=False):
    aapt, signer = android_tools(sdk)
    manifest = json.loads((ROOT / "docs/contract/samples/manifest.json").read_text(encoding="utf-8"))
    metadata = subprocess.check_output([aapt, "dump", "badging", apk], encoding="utf-8", errors="replace")
    for field, expected in (("name", PACKAGE), ("versionCode", manifest["code"]), ("versionName", manifest["app"])):
        require(f"{field}='{expected}'" in metadata.splitlines()[0], f"Expected {field} {expected}")
    require("application-debuggable" not in metadata, "Debuggable APK")
    require("name='android.permission.INTERNET'" in metadata, "Missing internet permission")
    # Catch a template upgrade or renderer change that drops older tablets.
    minimum = re.search(r"^sdkVersion:'(\d+)'", metadata, re.M)
    require(minimum and int(minimum[1]) <= 24, "APK must support Android 7.0 (API 24)")
    graphics = re.search(r"uses-gl-es:\s*'(0x[0-9a-fA-F]+)'", metadata)
    require(graphics and int(graphics[1], 16) <= 0x30000, "APK must support OpenGL ES 3.0")
    sizes = re.search(r"^supports-screens:(.*)$", metadata, re.M)
    for size in ("small", "normal", "large", "xlarge"):
        require(sizes and f"'{size}'" in sizes[1], f"Missing {size} screen support")
    for arch in ("arm64-v8a", "armeabi-v7a"):
        require(f"'{arch}'" in metadata, f"Missing {arch}")
    with zipfile.ZipFile(apk) as z:
        names = set(z.namelist())
        for path in (ROOT / "content").rglob("*.json"):
            name = "assets/" + path.relative_to(ROOT).as_posix()
            require(name in names, f"Missing {name}")
            require(json.loads(z.read(name)) == json.loads(path.read_bytes()), f"Outdated {name}")
        require("assets/project.binary" in names, "Missing Godot project")
        require(not any(p.startswith(("assets/tools/", "assets/tests/", "assets/spec/")) for p in names),
                "Test or development content in release")
    print(f"{PACKAGE} {manifest['app']} ({manifest['code']}) contents OK")
    if unsigned:
        print("Inspection only. Skipped signature check. Do not distribute.")
        return
    verify_signer(signer, apk)
    print("Signature verified against the original Acorn signing certificate")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--sdk", type=Path, default=os.getenv("ANDROID_SDK") or os.getenv("ANDROID_HOME"))
    parser.add_argument("--unsigned", action="store_true", help="inspect contents only, never for distribution")
    args = parser.parse_args()
    if not args.sdk:
        parser.error("Provide --sdk or set ANDROID_HOME")
    try:
        verify(args.apk.resolve(), args.sdk, args.unsigned)
    except (ValueError, OSError, subprocess.CalledProcessError, zipfile.BadZipFile) as err:
        sys.exit(f"APK check failed: {err}")


if __name__ == "__main__":
    main()
