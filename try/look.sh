#!/bin/bash
# Temporary: pictures of the app on a real Android, printed as text in the log (files cannot be fetched from here).
cd "$(dirname "$0")/.."; P=pl.codecards
sed -n '/^dump()/,/^tap()/p' tests/smoke.sh | sed '$d' > h.sh; sed -n '/^tap()/,/F=1; fi; }$/p' tests/smoke.sh >> h.sh; . ./h.sh
pic() { sleep 1; adb exec-out screencap -p > p.png; echo "PICTURE $1 $(stat -c %s p.png)"; base64 -w 3000 p.png; echo "END $1"; }
start() { adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 2; }
adb install -r CodeCards.apk; adb shell wm size; adb shell wm density; start
pic home; tap 'Start: 5 cards'; pic card; dump; screen; tap 'I have a guess'; pic choices; tap '0\.17'; pic answer; dump; screen
adb shell input swipe 300 1600 300 500 400; pic answer-below
adb shell cmd uimode night yes; sleep 4; pic answer-dark; tap '‹ Home'; pic home-dark; tap 'Look up.*'; pic look-dark; adb shell input keyevent 4; adb shell cmd uimode night no; sleep 4
tap 'New idea.*'; pic idea; adb shell input keyevent 4; sleep 1; tap 'More.*'; pic more; adb shell input keyevent 4; sleep 1
adb shell settings put system font_scale 1.5; sleep 4; tap 'Continue: 4 left'; pic card-big; tap 'I have a guess'; pic choices-big; tap '2'; pic answer-big; adb shell settings put system font_scale 1.0; sleep 3
adb shell wm size 720x1280; adb shell wm density 320; sleep 5; dump; screen; pic answer-small; tap 'Next card'; pic card-small; exit 0
