#!/bin/bash
# Repeats the token step and prints why the app closed, when it does.
P=pl.codecards; adb install -r dist/CodeCards-0.1.2.apk; adb logcat -G 8M
pos() { adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml > u.xml; python3 - "$1" <<'PY'
import re,sys,xml.etree.ElementTree as E
for n in E.parse('u.xml').getroot().iter('node'):
    if n.get('text')==sys.argv[1] or n.get('class')==sys.argv[1]:
        a=list(map(int,re.findall(r'\d+',n.get('bounds')))); print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
}
for i in $(seq 10); do
  adb shell am force-stop $P; adb logcat -b all -c; adb shell am start -W -n $P/.MainActivity >/dev/null; sleep 3
  B=$(pos Settings); [ -n "$B" ] || { sleep 4; B=$(pos Settings); }; adb shell input tap $B; sleep 2; B=$(pos android.widget.EditText); A=$(adb shell pidof $P)
  T0=$(date +%s); adb shell input tap $B; sleep 2; A1=$(adb shell pidof $P); adb shell input text github_pat_SMOKESMOKESMOKESMOKE7890; sleep 1; A2=$(adb shell pidof $P); adb shell input keyevent 66; sleep 2; A3=$(adb shell pidof $P)
  TOP=$(adb shell dumpsys activity activities | grep -m1 -E "topResumedActivity|mResumedActivity"); echo "ROUND $i field=$B pid $A / tap $A1 / text $A2 / enter $A3 | $TOP"
  if [ -z "$A3" ] || [ "$A" != "$A3" ] || ! echo "$TOP" | grep -q $P; then
    echo "CLOSED in round $i"; adb logcat -b all -d -v time | grep -vE "GoogleApi|Finsky" | grep -E "$P|chromium|cr_|Fatal|FATAL|lowmemory|lmkd|am_kill|am_proc_died|am_crash|wm_|died|DEBUG|libc|tombstone|Autofill|autofill" | cut -c1-260 | tail -70; fi
done
adb shell dumpsys package com.google.android.webview | grep -m1 versionName; adb shell cat /proc/meminfo | head -3
