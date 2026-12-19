#!/bin/zsh
# Double-click to play. (The first time: right-click > Open.)
cd "$(dirname "$0")"
G="$(command -v godot || ls /opt/homebrew/bin/godot /usr/local/bin/godot /Applications/Godot.app/Contents/MacOS/Godot 2>/dev/null | head -1)"
if [[ -z "$G" ]]; then
  echo "This game needs Godot 4.8. Install it with:  brew install --cask godot"
  read -k1 "?Press any key to close."
  exit 1
fi
[[ -d .godot/imported ]] || "$G" --headless --path . --import >/dev/null 2>&1
exec "$G" --path .
