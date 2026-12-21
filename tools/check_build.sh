#!/bin/zsh
# Plays the finished downloads for a few seconds each (no window, no sound) to make sure the game inside them works.
# The Windows and Linux programs can't run on a Mac, but the game packed inside them can.
OUT="${BUILD_DIR:-$(cd "$(dirname "$0")/.." && pwd)/builds}"
OUT="${OUT:A}"      # (a short path like builds/next would be looked for in the wrong folder below)
T="${TMPDIR:-/tmp}/fog-build"; mkdir -p "$T"
A="--headless --fixed-fps 60"
F=(--solo --profile=test_build --mute --probe --exit-after=12)
"$OUT/Fog Apocalypse.app/Contents/MacOS/Fog Apocalypse" ${=A} -- $F > "$T/mac.log" 2>&1 &
(cd "$T" && godot ${=A} --main-pack "$OUT/windows/Fog Apocalypse/FogApocalypse.exe" -- $F) > "$T/windows.log" 2>&1 &
(cd "$T" && godot ${=A} --main-pack "$OUT/linux/Fog Apocalypse/FogApocalypse.x86_64" -- $F) > "$T/linux.log" 2>&1 &
wait
# Two copies of the built Mac app together: the host presses "Try again" while a busy friend is sending. On a mistake
# there the editor only logs an error; the built app crashes (that was Goat War's "kicked out after next battle").
P=$((29000 + RANDOM % 900))
APP="$OUT/Fog Apocalypse.app/Contents/MacOS/Fog Apocalypse"
("$APP" --headless --max-fps 60 -- --host --port=$P --no-foes --restart-after=4 --profile=test_build_h --name=Boss --mute --probe --exit-after=30 > "$T/wifi_host.log" 2>&1; echo "EXIT $?" >> "$T/wifi_host.log") &
sleep 3
("$APP" --headless --max-fps 60 -- --join=127.0.0.1 --port=$P --busy --profile=test_build_f --name=Pal --mute --probe --exit-after=24 > "$T/wifi_friend.log" 2>&1; echo "EXIT $?" >> "$T/wifi_friend.log") &
# And the way a kid joins: the built app finds a game on the list and presses that game's own button (no code).
("$APP" --headless --max-fps 60 -- --host --port=$((P+50)) --disc-port=$((P+2050)) --no-foes --profile=test_build_h2 --name=Boss --mute --probe --exit-after=26 > "$T/find_host.log" 2>&1; echo "EXIT $?" >> "$T/find_host.log") &
sleep 3
("$APP" --headless --max-fps 60 -- --page=together --find --disc-port=$((P+2050)) --profile=test_build_f2 --name=Pal --mute --probe --exit-after=20 > "$T/find_friend.log" 2>&1; echo "EXIT $?" >> "$T/find_friend.log") &
wait
bad=0
fj=$(grep -c 'people=2' "$T/find_host.log"); fe=$(grep -c 'SCRIPT ERROR\|^ERROR' "$T/find_host.log" "$T/find_friend.log" | awk -F: '{s+=$2} END {print s}')
echo "mac, found on the list and joined with its button: $fj status lines with both players, $fe errors, $(grep -c '^ok     found a game' "$T/find_friend.log") button pressed"
(( fj >= 2 && fe == 0 )) && grep -q '^ok     found a game' "$T/find_friend.log" && grep -q 'EXIT 0' "$T/find_host.log" && grep -q 'EXIT 0' "$T/find_friend.log" || { bad=1; grep -m5 'ERROR\|FAILED' "$T/find_host.log" "$T/find_friend.log"; }
after=$(sed -n '/CHECK the host presses/,$p' "$T/wifi_host.log" | grep -c 'people=2')
fa=$(grep -c 'people=2' "$T/wifi_friend.log")
e=$(grep -c 'SCRIPT ERROR\|^ERROR' "$T/wifi_host.log" "$T/wifi_friend.log" | awk -F: '{s+=$2} END {print s}')
echo "mac, two together, host presses Try again: $after status lines with both players afterwards, $e errors, host $(grep EXIT "$T/wifi_host.log"), friend $(grep EXIT "$T/wifi_friend.log")"
(( after >= 2 && fa >= 4 && e == 0 )) && grep -q 'EXIT 0' "$T/wifi_host.log" && grep -q 'EXIT 0' "$T/wifi_friend.log" || { bad=1; grep -m5 'ERROR' "$T/wifi_host.log" "$T/wifi_friend.log"; }
for o in mac windows linux; do
  n=$(grep -c '^GAME peer=1' "$T/$o.log"); e=$(grep -c 'SCRIPT ERROR\|^ERROR' "$T/$o.log")
  echo "$o: $n status lines, $e errors"
  (( n >= 2 && e == 0 )) || { bad=1; grep -m5 'ERROR' "$T/$o.log"; }
done
exit $bad
