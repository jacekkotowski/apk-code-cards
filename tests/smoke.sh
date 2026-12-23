#!/bin/bash
# In the emulator: open the app, answer one card, look at the answer, close the app and check that the answer was kept.
cd "$(dirname "$0")/.."; P=pl.codecards; F=0; N=$(grep -hc '^      "id"' app/assets/packs/*-*.json | paste -sd+ | bc)
dump() { adb shell uiautomator dump /sdcard/u.xml > /dev/null 2>&1; adb shell cat /sdcard/u.xml > smoke_ui.xml 2>/dev/null; }
# Middle of the first thing on the screen whose text or description matches (whole text, extended regex); waits up to 30 s.
find_text() { local i b; for i in $(seq 15); do dump; b=$(python3 - "$1" <<'PY'
import re,sys,xml.etree.ElementTree as E
try: r=E.parse('smoke_ui.xml').getroot()
except Exception: sys.exit()
for n in r.iter('node'):
    if any(re.fullmatch(sys.argv[1],n.get(k) or '') for k in ('text','content-desc')):
        a=list(map(int,re.findall(r'\d+',n.get('bounds'))));
        if a[2]>a[0] and a[3]>a[1]: print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
); [ -n "$b" ] && { echo "$b"; return; }; sleep 2; done; }
screen() { python3 -c "import xml.etree.ElementTree as E;print('  on the screen:',[n.get('text') or n.get('content-desc') for n in E.parse('smoke_ui.xml').getroot().iter('node') if n.get('text') or n.get('content-desc')])"; }
see() { if [ -n "$(find_text "$1")" ]; then echo "seen: $1"; else echo "NOT SEEN: $1"; screen; F=1; fi; }
tap() { local b; b=$(find_text "$1"); if [ -n "$b" ]; then adb shell input tap $b; sleep 1; echo "tapped: $1"; else echo "NOT FOUND: $1"; screen; F=1; fi; }
adb install -r CodeCards.apk || exit 1
adb logcat -c; adb shell am start -W -n $P/.MainActivity
see "0 to repeat, $N new"; adb exec-out screencap -p > smoke_home.png
tap 'Start learning'; see 'What is share in the first row\?'; adb exec-out screencap -p > smoke_card.png
tap 'I have a guess'; tap '0\.17'; see 'The answer is 0\.25'; adb exec-out screencap -p > smoke_answer.png
adb shell input keyevent 4; see "0 to repeat, $((N-1)) new"
adb shell am force-stop $P; adb shell am start -W -n $P/.MainActivity; see "0 to repeat, $((N-1)) new"
tap 'Settings'; see 'Save token'
B=$(python3 - <<'PY'
import re,xml.etree.ElementTree as E
for n in E.parse('smoke_ui.xml').getroot().iter('node'):
    if n.get('class')=='android.widget.EditText': a=list(map(int,re.findall(r'\d+',n.get('bounds')))); print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
); [ -n "$B" ] || { echo "NOT FOUND: the token field"; F=1; }
adb shell input tap $B; sleep 2; adb shell input text github_pat_SMOKESMOKESMOKESMOKE7890; sleep 1; adb shell input keyevent 66
see 'It ends in 7890'; adb exec-out screencap -p > smoke_settings.png
adb shell am force-stop $P; adb shell am start -W -n $P/.MainActivity; tap 'Settings'; see 'It ends in 7890'; adb shell input keyevent 4
tap 'Save a backup'; sleep 4; dump; if grep -q "code-cards-" smoke_ui.xml; then echo "seen: the save screen with the backup's name"; else echo "NOT SEEN: the save screen"; F=1; fi
adb exec-out screencap -p > smoke_backup.png
adb logcat -d > logcat.txt; if grep -A4 "FATAL EXCEPTION" logcat.txt | grep -q $P; then echo "The app crashed"; F=1; fi
[ $F = 0 ] && echo "SMOKE PASSED" || echo "SMOKE FAILED"; exit $F
