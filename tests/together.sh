#!/bin/zsh
# Two copies of the game on this computer, playing together (no windows, no sound, in real time: about 40 s).
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/fog-tests"; mkdir -p "$OUT"
P=$((25000 + RANDOM % 900))
godot --headless --max-fps 60 --path . -- --host --port=$P --no-foes --test=host --profile=test_host --name=Boss --mute --exit-after=100 > "$OUT/host.log" 2>&1 &
sleep 3
godot --headless --max-fps 60 --path . -- --join=127.0.0.1 --port=$P --test=friend --profile=test_friend --name=Pal --mute --exit-after=95 > "$OUT/friend.log" 2>&1 &
wait
bad=0
for t in host friend; do
  echo "== $t"
  grep -E '^(FAILED|RESULT)|SCRIPT ERROR|^ERROR' "$OUT/$t.log" | sort | uniq -c | head -20
  grep -q "RESULT $t: .* 0 FAILED" "$OUT/$t.log" || bad=1
done
exit $bad
