#!/bin/zsh
# Builds Knight Lore.app with Godot into ~/Developer/Builds/knightlore-reimagined.
#
#   ./bundle_app.sh           build the app
#   ./bundle_app.sh --guide   build the app and the PDF user guide
set -euo pipefail

HERE="${0:A:h}"
BUILD_DIR="${KNIGHTLORE_BUILD_DIR:-$HOME/Developer/Builds/knightlore-reimagined}"
GODOT="${GODOT:-$HOME/Developer/Tools/Godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
APP="$BUILD_DIR/Knight Lore.app"
RELEASE_DIR="$HOME/Documents/Programming Projects/Games/Knight Lore"

[[ -x $GODOT ]] || { echo "Godot 4.7.2 not found at $GODOT" >&2; exit 1; }
mkdir -p "$BUILD_DIR"

"$GODOT" --headless --path "$HERE" --import >/dev/null
rm -rf "$APP"
"$GODOT" --headless --path "$HERE" --export-release macOS "$APP" >/dev/null
codesign --verify --deep --strict "$APP"
echo "Built $APP"

if [[ "${1:-}" == --guide ]]; then
    python3 "$HOME/Developer/BBCGameKit/Tools/build_guide.py" "$HERE/docs/guide"
    [[ -d $RELEASE_DIR ]] && cp -f "$HERE/KnightLore_UserGuide.pdf" "$RELEASE_DIR/"
fi
