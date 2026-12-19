#!/bin/zsh
# Plays the finished downloads for a few seconds each (no window, no sound) to make sure the game inside them works.
# The Windows and Linux programs can't run on a Mac, but the game packed inside them can.
OUT="${BUILD_DIR:-$(cd "$(dirname "$0")/.." && pwd)/builds}"
T="${TMPDIR:-/tmp}/fog-build"; mkdir -p "$T"
A="--headless --fixed-fps 60"
F=(--solo --profile=test_build --mute --probe --exit-after=12)
"$OUT/Fog Apocalypse.app/Contents/MacOS/Fog Apocalypse" ${=A} -- $F > "$T/mac.log" 2>&1 &
(cd "$T" && godot ${=A} --main-pack "$OUT/windows/Fog Apocalypse/FogApocalypse.exe" -- $F) > "$T/windows.log" 2>&1 &
(cd "$T" && godot ${=A} --main-pack "$OUT/linux/Fog Apocalypse/FogApocalypse.x86_64" -- $F) > "$T/linux.log" 2>&1 &
wait
bad=0
for o in mac windows linux; do
  n=$(grep -c '^GAME peer=1' "$T/$o.log"); e=$(grep -c 'SCRIPT ERROR\|^ERROR' "$T/$o.log")
  echo "$o: $n status lines, $e errors"
  (( n >= 2 && e == 0 )) || { bad=1; grep -m5 'ERROR' "$T/$o.log"; }
done
exit $bad
