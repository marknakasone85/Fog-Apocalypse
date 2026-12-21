#!/bin/zsh
# Everything that has ever gone wrong over Wi-Fi, in about two minutes: two copies of the game on this computer.
# Add a case here for every new Wi-Fi bug. It must end with ALL GOOD.
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/fog-tests"; mkdir -p "$OUT"
A=(--headless --max-fps 60 --path .)
B=$((28000 + RANDOM % 800))
pair() {   # name port host-test friend-test [link: loss jitter stall_at stall_s] [extra friend flags] [extra host flags]
  local n=$1 p=$2 fp=$2
  if [[ -n "$5" ]]; then fp=$(($2 + 1000)); python3 tests/badwifi.py $fp $p $5 $6 ${7:-0} ${8:-0} 100 > "$OUT/$n.link.log" 2>&1 & fi
  godot $A -- --host --port=$p ${=10} --no-foes --test=$3 --probe --profile=test_${n}h --name=Boss --mute --exit-after=95 > "$OUT/$n.host.log" 2>&1 &
  sleep 3
  godot $A -- --join=127.0.0.1 --port=$fp ${=9} ${4:+--test=$4} --probe --profile=test_${n}f --name=Pal --mute --exit-after=88 > "$OUT/$n.friend.log" 2>&1 &
}
pair restart $B crash_host crash_friend
pair rejoin $((B+1)) rejoin_host rejoin_friend "" "" "" "" "--keep-rejoin"
wait
pair play $((B+2)) host friend
pair badplay $((B+3)) ride_host ride_friend 6 90
wait
pair ride $((B+4)) ride_host ride_friend
pair code $((B+5)) wifi_host "" "" "" "" "" "--code=9999" "--code=1234"
wait
pair code2 $((B+8)) wifi_host "" "" "" "" "" "--code=1234" "--code=1234"
# Finding a game and getting into it the way a kid does (the list, its own button), on ports of their own:
duo() {   # name port "host flags" "friend flags" [seconds the host starts after the friend]
  local n=$1 p=$2 d=$(($2 + 2000))
  if [[ -n "$5" ]]; then
    godot $A -- ${=4} --port=$p --probe --profile=test_${n}f --name=Pal --mute --exit-after=40 > "$OUT/$n.friend.log" 2>&1 &
    sleep $5
    godot $A -- --host --port=$p ${=3} --no-foes --probe --profile=test_${n}h --name=Boss --mute --exit-after=30 > "$OUT/$n.host.log" 2>&1 &
  else
    godot $A -- --host --port=$p --disc-port=$d ${=3} --no-foes --probe --profile=test_${n}h --name=Boss --mute --exit-after=36 > "$OUT/$n.host.log" 2>&1 &
    sleep 3
    godot $A -- --page=together --disc-port=$d ${=4} --probe --profile=test_${n}f --name=Pal --mute --exit-after=30 > "$OUT/$n.friend.log" 2>&1 &
  fi
}
duo find $((B+10)) "" "--find"
duo ask $((B+12)) "--no-bcast" "--find"
wait
duo deaf $((B+14)) "" "--no-ask"
duo late $((B+16)) "" "--join=127.0.0.1" 10
wait
pair stall $((B+6)) wifi_host stall_friend 0 0 12 7
pair bye $((B+7)) bye_host bye_friend
wait
bad=0
say() { printf '%-58s %s\n' "$1" "$2"; [[ "$2" == ok ]] || bad=1; }
errs() { grep -c 'SCRIPT ERROR' "$OUT/$1.host.log" "$OUT/$1.friend.log" | awk -F: '{s+=$2} END {print s}'; }
good() { grep -q "RESULT .*: [1-9][0-9]* ok, 0 FAILED" "$OUT/$1.$2.log" && echo ok || echo FAILED; }
both() { [[ $(good $1 host) == ok && $(good $1 friend) == ok && $(errs $1) == 0 ]] && echo ok || echo "FAILED ($(errs $1) errors)"; }
same() { [[ -n "$(grep -h '^SUM' "$OUT/$1.host.log")" && "$(grep -h '^SUM' "$OUT/$1.host.log")" == "$(grep -h '^SUM' "$OUT/$1.friend.log")" ]] && echo ok || echo FAILED; }
say "the host presses Try again with a busy friend connected" "$([[ $(good restart host) == ok && $(errs restart) == 0 ]] && echo ok || echo "FAILED ($(errs restart) errors)")"
say "a friend drops out and comes back with their things" "$(both rejoin)"
say "  ... with one click on Join again, and it's all in the log" "$(grep -q '^ok     the menu offers Join again' "$OUT/rejoin.friend.log" && echo ok || echo FAILED)"
say "two players: mask, door, traps, revive, cave, ending" "$(both play)"
say "driving together, fires, bodies, crawling back" "$(both ride)"
say "  ... and both computers agree at the end" "$(same ride)"
say "the same over bad Wi-Fi (6% lost, up to 90 ms late)" "$(both badplay)"
say "  ... and both computers still agree" "$(same badplay)"
in2() { [[ $(grep -c 'people=2' "$OUT/$1.host.log") -ge 2 && $(errs $1) == 0 ]] && echo ok || echo "FAILED ($(errs $1) errors)"; }
say "no code needed: found on the list, joined with its own button" "$(grep -q '^ok     found a game' "$OUT/find.friend.log" && in2 find)"
say "  ... and found by asking, when the Wi-Fi loses the shouts" "$(grep -q '^ok     found a game' "$OUT/ask.friend.log" && in2 ask)"
say "a game that's heard but can't be reached: the list says so" "$(grep -q 'NET can hear Boss.s bunker but can.t reach it' "$OUT/deaf.friend.log" && ! grep -q 'people=2' "$OUT/deaf.host.log" && echo ok || echo FAILED)"
say "the host opens 10 s late: joining keeps trying and gets in" "$(grep -q 'NET Connected on try [2-9]' "$OUT/late.friend.log" && in2 late)"
say "a host that asks for a code lets the right one in" "$(in2 code2)"
say "a wrong join code is turned away" "$(grep -q 'NET Wrong code' "$OUT/code.friend.log" && ! grep -q 'people=2' "$OUT/code.host.log" && echo ok || echo FAILED)"
say "the Wi-Fi dies for 7 s: the screen says so, nobody is thrown out" "$([[ $(good stall friend) == ok && $(errs stall) == 0 ]] && echo ok || echo "FAILED ($(errs stall) errors)")"
say "the host leaves: the friend is told at once, and why" "$(both bye)"
for n in restart rejoin play ride badplay stall bye find ask late; do grep -h '^FAILED' "$OUT/$n.host.log" "$OUT/$n.friend.log" | sed "s/^/   $n: /" | head -5; done
[[ $bad == 0 ]] && echo "ALL GOOD" || echo "DO NOT RELEASE"
exit $bad
