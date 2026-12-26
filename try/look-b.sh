#!/bin/bash
# Temporary: 0.5 on a small phone (360 x 640): dark, then light with text half as large again.
cd "$(dirname "$0")/.."; . try/help.sh; adb shell svc wifi disable; adb shell svc data disable; adb install -r CodeCards.apk; adb shell wm size 1080x1920; adb shell wm density 480; H=1920; adb shell cmd uimode night yes; sleep 2
card SQL GROUP 'It counts what.*'; tap 'Ask me this card'; pic sql-question; tap 'I have a guess'; press 5; see '✗ 5 .*'; pic sql-answer
card ggplot2 Bergen 'A name without a colour.*'; pic gg-read-dark; tap 'Write it'; tap 'geom_col\(\)'; see 'Not yet.*'; pic gg-wrong-dark
card Tidymodels step_mutate 'A formula learns nothing.*'; tap 'Ask me this card'; pic tm-question; tap 'I have a guess'; press 6; see '✗ 6 .*'; pic tm-answer
adb shell cmd uimode night no; adb shell settings put system font_scale 1.5; sleep 2; again; tap 'ggplot2'; pic home-150
card DAX quarter 'A quarter without a plan.*'; tap 'Write it'; pic dax-write-150; tap '(?s).*IF\(\[Sold\],.*'; see 'Not yet.*'; pic dax-wrong-150
card Tidymodels rsq 'Twice too big.*'; tap 'Ask me this card'; pic tm-150; [ $F = 0 ] && echo "LOOK PASSED" || echo "LOOK FAILED"; exit $F
