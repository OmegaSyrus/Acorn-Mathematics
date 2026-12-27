#!/bin/sh
# Builds the PC versions (docs/desktop.md):
#   build/acorn-math-linux-x86_64.tar.gz  one folder acorn-math/ for MAXX on
#       tester1 (start file acorn-math, maxx-app.json, cover.png)
#   build/acorn-math-windows-x86_64.zip   AcornMath.exe (game data inside)
#   build/acorn-math-steam-deck.tar.gz    the Linux game with an installer
#       for SteamOS (docs/steam-deck.md). It is a test build: the same
#       release game with the Debug menu on (the "test_tools" feature,
#       logic/core/build_info.gd). --store makes it without, for selling.
# Needs Godot 4.7.2 with the linux_release.x86_64 and
# windows_release_x86_64.exe export templates.
set -e
STORE=""
[ "$1" = "--store" ] && STORE=1
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
rm -rf build/linux build/windows build/steam-deck
mkdir -p build/linux/acorn-math build/windows
"$GODOT" --headless --path . --export-release "Linux" build/linux/acorn-math/acorn-math.x86_64 </dev/null
"$GODOT" --headless --path . --export-release "Windows" build/windows/AcornMath.exe </dev/null
cp tools/desktop/acorn-math tools/desktop/maxx-app.json build/linux/acorn-math/
chmod +x build/linux/acorn-math/acorn-math build/linux/acorn-math/acorn-math.x86_64
python3 -I tools/desktop/make_cover.py build/linux/acorn-math/cover.png
tar -C build/linux -czf build/acorn-math-linux-x86_64.tar.gz acorn-math
# Steam Deck: the same game, with Steam's pictures instead of MAXX's files
DECK=build/steam-deck/acorn-math-steam-deck
mkdir -p "$DECK/game"
if [ -n "$STORE" ]; then
	cp build/linux/acorn-math/acorn-math.x86_64 build/linux/acorn-math/*.pck "$DECK/game/"
else
	"$GODOT" --headless --path . --export-release "Steam Deck test" "$DECK/game/acorn-math.x86_64" </dev/null
fi
cp tools/desktop/acorn-math "$DECK/game/"
chmod +x "$DECK/game/acorn-math" "$DECK/game/acorn-math.x86_64"
cp tools/desktop/steam-deck/add_to_steam.py "$DECK/game/"
mkdir "$DECK/game/steam-art"
cp tools/desktop/steam-art/*.png "$DECK/game/steam-art/"
cp tools/desktop/steam-art/icon.png "$DECK/game/icon.png"
cp tools/desktop/steam-deck/install-acorn-math.sh tools/desktop/steam-deck/README.txt "$DECK/"
chmod +x "$DECK/install-acorn-math.sh"
tar -C build/steam-deck --owner=0 --group=0 -czf build/acorn-math-steam-deck.tar.gz acorn-math-steam-deck
(cd build/windows && rm -f ../acorn-math-windows-x86_64.zip && zip -q -r ../acorn-math-windows-x86_64.zip AcornMath.exe)
ls -la build/*.tar.gz build/*.zip
