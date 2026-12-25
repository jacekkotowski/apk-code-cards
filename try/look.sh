#!/bin/bash
# Temporary: pictures of the app on a real Android, printed as text in the log (files cannot be fetched from here).
cd "$(dirname "$0")/.."; P=pl.codecards
sed -n '/^dump()/,/^tap()/p' tests/smoke.sh | sed '$d' > h.sh; sed -n '/^tap()/,/F=1; fi; }$/p' tests/smoke.sh >> h.sh; . ./h.sh
pic() { sleep 1; adb exec-out screencap -p > p.png; echo "PICTURE $1 $(stat -c %s p.png)"; base64 -w 3000 p.png; echo "END $1"; }
start() { adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 2; }
adb shell svc wifi disable; adb shell svc data disable; adb install -r CodeCards.apk; start
pic home; tap 'Start: 5 cards'; tap 'I have a guess'; tap '0\.17'; pic answer; tap 'Your 0\.17'; pic yours
adb shell cmd uimode night yes; sleep 4; pic yours-dark; tap 'Next card'; tap 'I have a guess'; tap '2'; tap 'Next card'; tap 'I have a guess'; tap '3'; tap 'Next card'; tap 'I have a guess'; tap '5'; pic join-dark
adb shell cmd uimode night no; sleep 4; tap 'Next card'; tap 'I have a guess'; tap '40'; tap 'Finish'; pic end; tap '‹ Home'; tap 'Look up.*'; pic look; adb shell input keyevent 4; sleep 1; tap 'New idea.*'; pic idea
adb shell input keyevent 4; sleep 1; tap 'More.*'; tap 'Check for new cards.*'; sleep 3; pic offline; tap 'OK'; tap 'Copilot token.*'; pic token; exit 0
