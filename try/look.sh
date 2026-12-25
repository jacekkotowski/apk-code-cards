#!/bin/bash
# Temporary: pictures of "Write it" on a real Android, printed as text in the log (files cannot be fetched from here).
cd "$(dirname "$0")/.."; P=pl.codecards
sed -n '/^dump()/,/^tap()/p' tests/smoke.sh | sed '$d' > h.sh; sed -n '/^tap()/,/F=1; fi; }$/p' tests/smoke.sh >> h.sh; . ./h.sh
pic() { sleep 1; adb exec-out screencap -p > p.png; echo "PICTURE $1 $(stat -c %s p.png)"; base64 -w 3000 p.png; echo "END $1"; }
start() { adb shell am force-stop $P; adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 2; }; back() { adb shell input keyevent 4; sleep 1; }
card() { start; tap 'Look up.*'; adb shell input tap 540 $1; sleep 1; adb shell input text "$2"; sleep 1; back; tap "$3"; tap 'Write it'; }
adb shell svc wifi disable; adb shell svc data disable; adb install -r CodeCards.apk; adb shell cmd uimode night yes; sleep 2
card 330 case_when 'Which line wins\?.*'; pic case; tap 'amount > 100 ~ "big"'; tap 'TRUE ~ "small"'; pic case-wrong; tap 'Try another line'; tap '\.default = "small"'; tap 'amount > 10 ~ "medium"'; pic case-end
adb shell cmd uimode night no; adb shell settings put system font_scale 1.3; sleep 2
card 340 pivot_longer 'From wide to long.*'; pic long-130; tap 'names_to = "month"'; tap 'names_to = "sold"'; pic long-wrong-130
card 340 left_join 'The join that added rows.*'; pic join-130
adb shell settings put system font_scale 1.5; sleep 2; card 350 left_join 'The join that added rows.*'; pic join-150; tap 'phones'; pic join-wrong-150; exit 0
