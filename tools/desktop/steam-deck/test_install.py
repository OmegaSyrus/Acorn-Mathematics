"""Runs the Deck installer in a made-up home folder with a made-up Steam:
a new install, an update, no Steam, a slow Steam, and somebody else's folder.
    python3 -I tools/desktop/steam-deck/test_install.py
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "steam-art")
NUMBER = 0xF1234567  # Steam's numbers have the top bit set

# writes what Steam would: another shortcut first, then the game
FAKE_STEAM = """#!/usr/bin/python3 -I
import re, struct, sys, time
time.sleep(%s)
exe = re.search('Exec=(.*)', open(sys.argv[1]).read()).group(1)
def text(k, v): return b'\\x01' + k + b'\\0' + v.encode() + b'\\0'
def entry(i, number, name, exe):
    return (b'\\x00' + str(i).encode() + b'\\0' + b'\\x02appid\\0' + struct.pack('<I', number)
            + text(b'AppName', name) + text(b'Exe', exe) + b'\\x02IsHidden\\0' + struct.pack('<I', 0)
            + b'\\x00tags\\0' + b'\\x08' + b'\\x08')
data = b'\\x00shortcuts\\0' + entry(0, 0x80000001, 'Other', '"/usr/bin/other"') + entry(1, %d, 'Acorn Math', exe) + b'\\x08\\x08'
open(%r, 'wb').write(data)
"""


class Install(unittest.TestCase):
    def setUp(self):
        self.home = tempfile.mkdtemp(prefix="acorn deck ")  # with spaces
        self.package = os.path.join(self.home, "Downloads", "acorn-math-steam-deck")
        self.game = os.path.join(self.home, "Games", "acorn-math")
        self.config = os.path.join(self.home, ".local/share/Steam/userdata/1234/config")
        self.bin = os.path.join(self.home, "bin")
        os.makedirs(self.bin)
        os.makedirs(self.config)
        os.makedirs(os.path.join(self.package, "game"))
        shutil.copy(os.path.join(HERE, "install-acorn-math.sh"), self.package)
        shutil.copy(os.path.join(HERE, "add_to_steam.py"), os.path.join(self.package, "game"))
        shutil.copytree(ART, os.path.join(self.package, "game", "steam-art"))
        shutil.copy(os.path.join(ART, "icon.png"), os.path.join(self.package, "game"))
        self.version("one")

    def tearDown(self):
        shutil.rmtree(self.home)

    def version(self, v):
        for f in ("acorn-math", "acorn-math.x86_64", "acorn-math.pck"):
            with open(os.path.join(self.package, "game", f), "w") as out:
                out.write("#!/bin/sh\necho %s\n" % v)

    def read(self, path):
        with open(path) as f:
            return f.read()

    def steam(self, after=0.0):
        path = os.path.join(self.bin, "steamos-add-to-steam")
        with open(path, "w") as f:
            f.write(FAKE_STEAM % (after, NUMBER, os.path.join(self.config, "shortcuts.vdf")))
        os.chmod(path, 0o755)

    def install(self, wait="6"):
        env = {"HOME": self.home, "PATH": self.bin + ":/usr/bin:/bin", "ACORN_MATH_WAIT": wait}
        return subprocess.run(["sh", os.path.join(self.package, "install-acorn-math.sh")], env=env,
                              capture_output=True, text=True, timeout=60)

    def grid(self):
        folder = os.path.join(self.config, "grid")
        return sorted(os.listdir(folder)) if os.path.isdir(folder) else []

    def pictures(self):
        return sorted(["%dp.png" % NUMBER, "%d.png" % NUMBER, "%d_hero.png" % NUMBER,
                       "%d_logo.png" % NUMBER, "%d_icon.png" % NUMBER])

    def test_new_install_then_update(self):
        self.steam(1.0)
        r = self.install()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("is in your Steam library", r.stdout)
        self.assertEqual(self.grid(), self.pictures())
        self.assertTrue(os.access(os.path.join(self.game, "acorn-math"), os.X_OK))
        entry = self.read(os.path.join(self.home, ".local/share/applications/acorn-math.desktop"))
        self.assertIn('Exec="%s/acorn-math"' % self.game, entry)
        # a picture somebody chose stays, and Steam is not asked twice
        mine = os.path.join(self.config, "grid", "%dp.png" % NUMBER)
        with open(mine, "w") as f:
            f.write("mine")
        os.remove(os.path.join(self.bin, "steamos-add-to-steam"))
        self.version("two")
        r = self.install()
        self.assertIn("is updated", r.stdout)
        self.assertIn("two", self.read(os.path.join(self.game, "acorn-math.pck")))
        self.assertEqual(self.read(mine), "mine")
        self.assertEqual(os.listdir(os.path.join(self.home, "Games")), ["acorn-math"])

    def test_no_steam(self):
        r = self.install()
        self.assertEqual(r.returncode, 0)
        self.assertIn("Steam was not found", r.stdout)
        self.assertTrue(os.path.exists(os.path.join(self.game, "acorn-math.x86_64")))

    def test_steam_does_not_answer(self):
        self.steam(5.0)
        r = self.install(wait="1")
        self.assertIn("run this once more", r.stdout)
        self.assertEqual(self.grid(), [])

    def test_leaves_another_folder_alone(self):
        os.makedirs(self.game)
        with open(os.path.join(self.game, "homework.txt"), "w") as f:
            f.write("keep")
        r = self.install()
        self.assertEqual(r.returncode, 1)
        self.assertEqual(os.listdir(self.game), ["homework.txt"])

    def test_game_is_running(self):
        os.makedirs(self.game)
        exe = os.path.join(self.game, "acorn-math.x86_64")
        # a shell waiting for a line: some systems' sleep will not run under another name
        shutil.copy(shutil.which("sh"), exe)
        running = subprocess.Popen([exe, "-c", "read line"], stdin=subprocess.PIPE)
        try:
            r = self.install()
            self.assertIsNone(running.poll(), "the stand-in for the game stopped by itself")
        finally:
            running.kill()
            running.communicate()
        self.assertEqual(r.returncode, 1)
        self.assertIn("is running", r.stdout)
        self.assertEqual(os.listdir(self.game), ["acorn-math.x86_64"])

    def test_half_a_package(self):
        shutil.rmtree(os.path.join(self.package, "game"))
        r = self.install()
        self.assertEqual(r.returncode, 1)
        self.assertFalse(os.path.exists(self.game))


if __name__ == "__main__":
    unittest.main()
