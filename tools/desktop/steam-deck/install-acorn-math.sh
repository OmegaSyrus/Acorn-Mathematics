#!/bin/sh
# Puts Acorn Math on a Steam Deck (docs/steam-deck.md). In Desktop Mode:
# double-click this file, choose Execute. It copies the game to
# ~/Games/acorn-math, adds it to the application menu and to the Steam
# library, and gives it its library pictures. Run it again with a newer
# package to update; the children's saves are kept (they live in
# ~/.local/share/acorn-math). It needs no password and changes nothing else.
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="${ACORN_MATH_DIR:-$HOME/Games/acorn-math}"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

say() {
	echo "$1"
	if [ -n "$DISPLAY$WAYLAND_DISPLAY" ] && command -v kdialog >/dev/null 2>&1; then
		kdialog --title "Acorn Math" "--$2" "$1" >/dev/null 2>&1
	fi
}
fail() {
	say "$1" error
	exit 1
}

[ -f "$HERE/game/acorn-math.x86_64" ] || fail "The game folder is missing. Extract the whole package first, then run this file from the extracted folder."
for exe in /proc/[0-9]*/exe; do
	[ "$(readlink "$exe" 2>/dev/null)" = "$DEST/acorn-math.x86_64" ] && fail "Acorn Math is running. Close it, then run this again."
done
if [ -e "$DEST" ] && [ ! -f "$DEST/acorn-math.x86_64" ]; then
	fail "$DEST is already there and is not Acorn Math. Nothing was changed."
fi

# the new copy is whole before the old one goes
mkdir -p "$(dirname "$DEST")" "$APPS" || fail "Could not make a folder for the game."
rm -rf "$DEST.new"
cp -R "$HERE/game" "$DEST.new" || { rm -rf "$DEST.new"; fail "Could not copy the game. Is the drive full?"; }
chmod +x "$DEST.new/acorn-math" "$DEST.new/acorn-math.x86_64"
rm -rf "$DEST"
mv "$DEST.new" "$DEST" || fail "Could not put the game in $DEST."

cat > "$APPS/acorn-math.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Acorn Math
Comment=Count, add and cross five worlds
Exec="$DEST/acorn-math"
Path=$DEST
Icon=$DEST/icon.png
Terminal=false
Categories=Game;Education;
DESKTOP
chmod +x "$APPS/acorn-math.desktop"

if ! command -v python3 >/dev/null 2>&1; then
	say "Acorn Math is installed in $DEST. In Steam, choose Add a Game, Add a Non-Steam Game, and pick Acorn Math." msgbox
	exit 0
fi
MESSAGE="$(python3 -I "$DEST/add_to_steam.py" "$APPS/acorn-math.desktop" "$DEST")"
say "$MESSAGE" msgbox
