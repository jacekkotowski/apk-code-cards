#!/bin/bash
# Temporary: the emulator test with the network off until the app is asked to look for new cards, because main still has the older ones.
cd "$(dirname "$0")/.."
sed -e 's/^adb install -r/adb shell svc wifi disable; adb shell svc data disable; adb install -r/' -e "s/tap 'Check for new cards\.\*'/adb shell svc wifi enable; adb shell svc data enable; sleep 12; tap 'Check for new cards.*'/" tests/smoke.sh > tests/smoke_now.sh
bash tests/smoke_now.sh
