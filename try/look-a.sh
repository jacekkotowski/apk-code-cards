#!/bin/bash
# Temporary: 0.5 on a real Android, light, as large as a Pixel 6.
cd "$(dirname "$0")/.."; . try/help.sh; adb shell svc wifi disable; adb shell svc data disable; adb install -r CodeCards.apk; adb shell cmd uimode night no; sleep 1
start; tap 'DAX'; pic home; tap 'Two fact tables.*'; pic topic
card DAX relationship 'The same number.*'; tap 'Ask me this card'; pic dax-question; tap 'I have a guess'; press 10; see '✗ 10 .*'; pic dax-answer
card ggplot2 outliers 'Invisible.*'; tap 'Ask me this card'; pic gg-question; tap 'I have a guess'; press 4; see '✗ 4 .*'; pic gg-answer
card ggplot2 outliers 'Invisible.*'; tap 'Write it'; pic gg-write; tap 'geom_boxplot\(outlier\.shape = NA\)'; see 'Not yet.*'; pic gg-wrong; [ $F = 0 ] && echo "LOOK PASSED" || echo "LOOK FAILED"; exit $F
