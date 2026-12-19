#!/bin/zsh
# Two copies of the game on this computer, playing together (no windows, no sound, in real time: about 40 s).
cd "$(dirname "$0")/.."
A=host; B=friend; [[ "$1" == ride ]] && { A=ride_host; B=ride_friend; }        # tests/together.sh ride = the vehicles
OUT="${TMPDIR:-/tmp}/fog-tests"; mkdir -p "$OUT"
P=$((25000 + RANDOM % 900))
godot --headless --max-fps 60 --path . -- --host --port=$P --no-foes --test=$A --profile=test_$A --name=Boss --mute --exit-after=100 > "$OUT/$A.log" 2>&1 &
sleep 3
godot --headless --max-fps 60 --path . -- --join=127.0.0.1 --port=$P --test=$B --profile=test_$B --name=Pal --mute --exit-after=95 > "$OUT/$B.log" 2>&1 &
wait
bad=0
for t in $A $B; do
  echo "== $t"
  grep -E '^(FAILED|RESULT)|SCRIPT ERROR|^ERROR' "$OUT/$t.log" | sort | uniq -c | head -20
  grep -q "RESULT $t: .* 0 FAILED" "$OUT/$t.log" || bad=1
done
exit $bad
