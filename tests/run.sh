#!/bin/zsh
# Plays the game by script and checks the rules, several tests at once (no window, no sound).
#   tests/run.sh                 all of them
#   tests/run.sh night traps     just these
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/fog-tests"; mkdir -p "$OUT"
names=("$@"); (( $# )) || names=(paths explore vehicles bunker monsters night traps loot raiders cave gore gear trader hard death after skip won credits flow sounds)
for t in $names; do
  quiet=--no-foes; [[ $t == night ]] && quiet=--foes      # (the night test needs them to turn up by themselves)
  level=normal; [[ $t == hard ]] && level=hard
  rm -f "$HOME/Library/Application Support/Godot/app_userdata/Fog Apocalypse/bunker_test_$t.save"
  if [[ $t == after ]]; then                      # (then the game it saved is opened again: afterload)
    ( godot --headless --fixed-fps 60 --path . -- --solo --no-foes --test=after --profile=test_after --mute --exit-after=330 > "$OUT/after.log" 2>&1
      godot --headless --fixed-fps 60 --path . -- --solo --no-foes --load --test=afterload --profile=test_after --mute --exit-after=120 > "$OUT/afterload.log" 2>&1 ) &
    continue
  fi
  if [[ $t == skip ]]; then                       # (started with the main menu's own buttons)
    godot --headless --fixed-fps 60 --path . -- "--press=After the fog,Start after the fog" --no-foes --test=skip --profile=test_skip --mute --exit-after=200 > "$OUT/skip.log" 2>&1 &
    rm -f "$HOME/Library/Application Support/Godot/app_userdata/Fog Apocalypse/bunker_test_lobbyskip.save"      # (and by a host, from the lobby)
    godot --headless --fixed-fps 60 --path . -- --page=lobby --port=25962 "--press=Start after the fog" --no-foes --test=lobbyskip --profile=test_lobbyskip --mute --exit-after=200 > "$OUT/lobbyskip.log" 2>&1 &
    continue
  fi
  if [[ $t == credits ]]; then                    # (Settings > Credits and licences, by its own buttons)
    godot --headless --fixed-fps 60 --path . -- "--press=Settings,Credits and licences" --test=credits --profile=test_credits --mute --exit-after=8 > "$OUT/credits.log" 2>&1 &
    continue
  fi
  if [[ $t == won ]]; then                        # (win, then the menu's Continue button: wonload)
    ( godot --headless --fixed-fps 60 --path . -- --solo --no-foes --test=won --profile=test_won --mute --exit-after=120 > "$OUT/won.log" 2>&1
      godot --headless --fixed-fps 60 --path . -- "--press=Continue after the fog" --no-foes --test=wonload --profile=test_won --mute --exit-after=120 > "$OUT/wonload.log" 2>&1 ) &
    continue
  fi
  if [[ $t == flow || $t == sounds ]]; then       # (these two aren't played inside a game)
    godot --headless --path . res://tests/$t.tscn -- --port=25950 --profile=test_$t --mute --exit-after=150 > "$OUT/$t.log" 2>&1 &
    continue
  fi
  godot --headless --fixed-fps 60 --path . -- --solo $quiet --difficulty=$level --test=$t --profile=test_$t --mute --exit-after=330 > "$OUT/$t.log" 2>&1 &
done
wait
(( ${names[(I)after]} )) && names+=(afterload)
(( ${names[(I)won]} )) && names+=(wonload)
(( ${names[(I)skip]} )) && names+=(lobbyskip)
bad=0
for t in $names; do
  echo "== $t"
  grep -E '^(ok|FAILED|RESULT)|SCRIPT ERROR|^ERROR' "$OUT/$t.log" | sort -u -k1,1 -k2 | grep -vE '^ok' | head -20
  grep -q "RESULT $t: .*0 FAILED" "$OUT/$t.log" || bad=1
done
exit $bad
