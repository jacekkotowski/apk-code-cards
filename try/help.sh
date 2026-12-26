# Shared by the temporary scripts: the functions of tests/smoke.sh, pictures as text in the log, buttons by their exact text, and a card by a word.
P=pl.codecards; F=0
grep -E '^(net\(\)|H=)' tests/smoke.sh > h.sh; sed -n '/^dump()/,/^tap()/p' tests/smoke.sh | sed '$d' >> h.sh; sed -n '/^tap()/,/F=1; fi; }$/p' tests/smoke.sh >> h.sh; . ./h.sh
pic() { sleep 1; adb exec-out screencap -p > p.png; echo "PICTURE $1 $(stat -c %s p.png)"; base64 -w 3000 p.png; echo "END $1"; }
back() { adb shell input keyevent 4; sleep 1; }
start() { adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 2; }; again() { adb shell am force-stop $P; start; }
middle() { dump; python3 - "$1" "$2" <<'PY'
import re,sys,xml.etree.ElementTree as E
for n in E.parse('smoke_ui.xml').getroot().iter('node'):
    if n.get('class')=='android.widget.'+sys.argv[1] and sys.argv[2] in ('',n.get('text'),n.get('content-desc')):
        a=list(map(int,re.findall(r'\d+',n.get('bounds')))); print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
}
press() { local b; b=$(middle Button "$1"); if [ -n "$b" ]; then adb shell input tap $b; sleep 1; echo "pressed: $1"; else echo "NO BUTTON: $1"; screen; F=1; fi; }
card() { again; tap "$1"; tap 'Look up.*'; adb shell input tap $(middle EditText ''); sleep 1; adb shell input text "$2"; sleep 1; back; tap "$3"; }
