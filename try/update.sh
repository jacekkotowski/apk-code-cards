#!/bin/bash
# Temporary: the signed 0.4 installed over the released 0.3. The progress must stay, and what was read right waits to be written.
cd "$(dirname "$0")/.."; P=pl.codecards; F=0
sed -n '/^dump()/,/^tap()/p' tests/smoke.sh | sed '$d' > h.sh; sed -n '/^tap()/,/F=1; fi; }$/p' tests/smoke.sh >> h.sh; . ./h.sh
pic() { sleep 1; adb exec-out screencap -p > p.png; echo "PICTURE $1 $(stat -c %s p.png)"; base64 -w 3000 p.png; echo "END $1"; }
start() { adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 2; }; back() { adb shell input keyevent 4; sleep 1; }
version() { adb shell dumpsys package $P | grep -m1 versionName; }
adb shell svc wifi disable; adb shell svc data disable; adb install dist/CodeCards-0.3.apk || F=1; version; start
tap 'Start: 5 cards'; tap 'I have a guess'; tap '0\.25'; see '✓ 0\.25 .*'; tap 'Next card'; tap 'I have a guess'; tap '3'; see '✗ 3 .*'; tap '‹ Home'; see '0 to repeat, 18 new'; pic old
adb install -r dist/CodeCards-0.4.apk || F=1; version; start; see '1 to write, 18 new'; pic updated
tap 'Look up.*'; see 'Share within a store.*to write'; see 'One row per what\?.*back tomorrow'; pic list; back
tap 'Start: 5 cards'; see 'Write it: each sale.s share of its store'; tap 'group_by\(store\)'; tap '(?s).*amount / sum\(amount\).*'; see '✓ group_by\(\) comes first.*'; pic first
tap 'Next card'; see '.*[?]'; tap '‹ Home'; see '18 new'; pic after
[ $F = 0 ] && echo "UPDATE PASSED" || echo "UPDATE FAILED"; exit $F
