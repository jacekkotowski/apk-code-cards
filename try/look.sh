#!/bin/bash
# Temporary: pictures of "Write it" on a real Android, printed as text in the log (files cannot be fetched from here).
cd "$(dirname "$0")/.."; P=pl.codecards
sed -n '/^dump()/,/^tap()/p' tests/smoke.sh | sed '$d' > h.sh; sed -n '/^tap()/,/F=1; fi; }$/p' tests/smoke.sh >> h.sh; . ./h.sh
pic() { sleep 1; adb exec-out screencap -p > p.png; echo "PICTURE $1 $(stat -c %s p.png)"; base64 -w 3000 p.png; echo "END $1"; }
start() { adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 2; }; back() { adb shell input keyevent 4; sleep 1; }
adb shell svc wifi disable; adb shell svc data disable; adb install -r CodeCards.apk; start
# Read two cards right, then the next set begins with writing them.
tap 'Look up.*'; tap 'One row per what\?.*'; pic read; tap 'Ask me this card'; tap 'I have a guess'; tap '2'; tap 'Back to the list'; back; pic home
tap 'Start: 5 cards'; pic write; tap 'mutate\(total = sum\(amount\)\)'; pic wrong; tap 'Try another line'; tap 'group_by\(store\)'; pic grouped; tap 'summarise\(total = sum\(amount\)\)'; pic written; tap 'Next card'; back
adb shell cmd uimode night yes; sleep 4
tap 'Look up.*'; tap 'Which line wins\?.*'; tap 'Write it'; pic case-dark; tap 'amount > 100 ~ "big"'; tap 'TRUE ~ "small"'; pic case-wrong-dark; back; back; back
adb shell settings put system font_scale 1.3; sleep 4; start; tap 'Look up.*'; tap 'From wide to long.*'; tap 'Write it'; pic large-dark; exit 0
