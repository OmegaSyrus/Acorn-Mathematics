"""Adds Acorn Math to the Steam library and gives it its pictures. The
installer runs this (install-acorn-math.sh); it prints one message for the
grown-up at the end.
    python3 -I add_to_steam.py ~/.local/share/applications/acorn-math.desktop ~/Games/acorn-math

Steam adds the shortcut itself (steamos-add-to-steam on SteamOS, else the
steam://addnonsteamgame link that script opens). Steam gives every shortcut a
number, kept in userdata/<account>/config/shortcuts.vdf, and shows the
pictures named after it in the grid folder next to that file. This only reads
shortcuts.vdf, and only adds pictures.
"""
import os
import shutil
import struct
import subprocess
import sys
import time
import urllib.parse

NAME = "Acorn Math"
WAIT_S = float(os.environ.get("ACORN_MATH_WAIT", "20"))
PICTURES = {"portrait.png": "%dp.png", "wide.png": "%d.png", "hero.png": "%d_hero.png",
            "logo.png": "%d_logo.png", "icon.png": "%d_icon.png"}


def read_map(data, at):
    """One map of Steam's binary format, from `at`: (dict, where it ends)."""
    out = {}
    while at < len(data):
        kind = data[at]
        at += 1
        if kind == 8:  # the end of this map
            break
        end = data.index(0, at)
        key = data[at:end].decode("utf-8", "replace").lower()
        at = end + 1
        if kind == 0:
            out[key], at = read_map(data, at)
        elif kind == 1:
            end = data.index(0, at)
            out[key] = data[at:end].decode("utf-8", "replace")
            at = end + 1
        elif kind in (2, 3):  # a 32-bit number
            out[key] = struct.unpack_from("<I", data, at)[0]
            at += 4
        elif kind == 7:
            out[key] = struct.unpack_from("<Q", data, at)[0]
            at += 8
        else:
            raise ValueError("unknown entry %d" % kind)
    return out, at


def config_dirs():
    """The config folder of every Steam account on this machine."""
    found = []
    for root in ("~/.local/share/Steam", "~/.steam/steam", "~/.steam/root"):
        users = os.path.join(os.path.realpath(os.path.expanduser(root)), "userdata")
        if not os.path.isdir(users):
            continue
        for user in sorted(os.listdir(users)):
            config = os.path.join(users, user, "config")
            if user.isdigit() and user != "0" and os.path.isdir(config) and config not in found:
                found.append(config)
    return found


def shortcuts(game_dir):
    """[(config folder, number)] of the shortcuts that start this copy."""
    out = []
    for config in config_dirs():
        try:
            with open(os.path.join(config, "shortcuts.vdf"), "rb") as f:
                data, _ = read_map(f.read(), 0)
        except (OSError, ValueError, IndexError, struct.error):
            continue  # none yet, or Steam is writing it now
        for entry in data.get("shortcuts", {}).values():
            if isinstance(entry, dict) and entry.get("appid") and (game_dir + "/") in str(entry.get("exe", "")):
                out.append((config, entry["appid"]))
    return out


def add(desktop_file):
    """Asks Steam to add the shortcut. False when there is no Steam to ask."""
    if shutil.which("steamos-add-to-steam"):
        command = ["steamos-add-to-steam", desktop_file]
    elif shutil.which("steam"):
        open("/tmp/addnonsteamgamefile", "a").close()  # Steam wants to see this first
        command = ["steam", "steam://addnonsteamgame/" + urllib.parse.quote(desktop_file, safe="")]
    else:
        return False
    try:
        subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError:
        return False
    return True


def dress(found, game_dir):
    """Puts the pictures in place, but never over one somebody chose."""
    for config, number in found:
        grid = os.path.join(config, "grid")
        os.makedirs(grid, exist_ok=True)
        for picture, name in PICTURES.items():
            to = os.path.join(grid, name % number)
            if not os.path.exists(to):
                shutil.copyfile(os.path.join(game_dir, "steam-art", picture), to)


def main(desktop_file, game_dir):
    found = shortcuts(game_dir)
    if found:
        dress(found, game_dir)
        return "%s is updated. It is in your Steam library, under Non-Steam." % NAME
    if not add(desktop_file):
        return ("%s is installed in %s. Steam was not found: in Steam, choose Add a Game, "
                "Add a Non-Steam Game, and pick %s." % (NAME, game_dir, NAME))
    until = time.time() + WAIT_S
    while time.time() < until:
        found = shortcuts(game_dir)
        if found:
            dress(found, game_dir)
            return ("%s is in your Steam library, under Non-Steam. Go back to Game Mode to play. "
                    "Its pictures show once Steam has restarted." % NAME)
        time.sleep(0.5)
    return ("%s is installed, and Steam was asked to add it. If it is in your library, run this "
            "once more to give it its pictures. If not, open Steam first, then run this again." % NAME)


if __name__ == "__main__":
    print(main(os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])))
