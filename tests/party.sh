#!/bin/zsh
# Four copies of the game on this computer, then the host quits (no windows, no sound, real time: about 40 s).
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/fog-tests"; mkdir -p "$OUT"
P=$((26000 + RANDOM % 900))
A=(--headless --max-fps 60 --path .)
godot $A -- --host --port=$P --no-foes --test=party_host --profile=test_p1 --name=Boss --mute --exit-after=70 > "$OUT/p1.log" 2>&1 &
sleep 3
i=2
for n in Ann Bob Cat; do
  godot $A -- --join=127.0.0.1 --port=$P --test=party_friend --profile=test_p$i --name=$n --mute --exit-after=85 > "$OUT/p$i.log" 2>&1 &
  (( i++ )); [[ $n == Bob ]] && sleep 5
done
wait
bad=0
for i in 1 2 3 4; do
  echo "== player $i"
  grep -E '^(FAILED|RESULT)|back in the menu|SCRIPT ERROR|^ERROR' "$OUT/p$i.log" | sort | uniq -c | head -12
  grep -q '0 FAILED' "$OUT/p$i.log" || bad=1
done
grep -q FAILED <(grep '^FAILED' "$OUT"/p[1-4].log) && bad=1
exit $bad
