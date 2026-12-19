#!/bin/zsh
# Pictures of the game in a window that doesn't take the keyboard or mouse.  tests/shots.sh <folder> [name,name] [shots2]
cd "$(dirname "$0")/.."
mkdir -p "$1"
godot --path . --resolution 1600x900 --position ${POS:-40,40} -- --solo --no-foes --test=${3:-shots} --shots="$1" ${2:+--only=$2} --profile=test_shots ${QUALITY:+--quality=$QUALITY} --mute --exit-after=${EXIT:-75} 2>&1 | grep -E 'SHOT|SCRIPT ERROR|^ERROR|RESULT|SHADER' | sort | uniq -c | sort -rn | head -40
