#!/bin/zsh
# Does this Mac let the built game use the Wi-Fi? Starts the app the way a double-click does (not from this shell:
# a program started from a shell borrows the shell's permission, and two copies on one Mac never touch the Wi-Fi, so
# tests/wifi.sh cannot see this). Prints what the game could send, and what macOS has on file for it.
# If the Mac asks whether Fog Apocalypse may find devices on your local network, that question is for the owner.
#   tools/check_lan.sh                  the app in builds/
#   BUILD_DIR=builds/next tools/check_lan.sh
OUT="${BUILD_DIR:-$(cd "$(dirname "$0")/.." && pwd)/builds}"; [[ "$OUT" = /* ]] || OUT="$(cd "$(dirname "$0")/.." && pwd)/$OUT"
APP="$OUT/Fog Apocalypse.app"
LOG="$HOME/Library/Application Support/Godot/app_userdata/Fog Apocalypse/connection_test_lan.log"
rm -f "$LOG"
echo "program ID: $(dwarfdump --uuid "$APP/Contents/MacOS/Fog Apocalypse" | awk '/arm64/{print $2}')  (Godot's own, shared by every game, starts 4C4C44)"
open -n -g "$APP" --args --headless -- --page=together --lan-check --profile=test_lan --mute --exit-after=9
sleep 12
grep -h 'Sending on the Wi-Fi\|keeping the game\|lets the game' "$LOG" | sort -k2 | uniq -c -f1 | cut -c1-170
python3 - <<'P'
import plistlib
try:
    d = plistlib.load(open('/Library/Preferences/com.apple.networkextension.plist', 'rb')); o = d['$objects']
    res = lambda x: o[x.data] if isinstance(x, plistlib.UID) else x
    for x in o:
        if isinstance(x, dict) and 'SigningIdentifier' in x and 'fogapocalypse' in str(res(x['SigningIdentifier'])):
            asked, deny = res(x.get('MulticastPreferenceSet')), res(x.get('DenyMulticast'))
            print("macOS has on file: %s" % ("never answered: blocked" if not asked else ("switched OFF" if deny else "allowed")))
except Exception as e:
    print("couldn't read what macOS has on file:", e)
P
grep -q 'Sending on the Wi-Fi: OK, OK' "$LOG" && echo "THE WI-FI IS OPEN TO THE GAME" || { echo "THE MAC IS KEEPING THE GAME OFF THE WI-FI"; exit 1; }
