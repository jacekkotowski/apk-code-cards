#!/bin/bash
# Temporary: the signed 0.5 over the released 0.4, which has downloaded its 56 more cards, as on the owner's phone. Progress must stay; the other languages must be there at once, offline.
cd "$(dirname "$0")/.."; . try/help.sh; version() { adb shell dumpsys package $P | grep -m1 versionName; }
adb install dist/CodeCards-0.4.apk || F=1; version; start; sleep 5; tap 'More.*'; tap 'Check for new cards.*'; see '(No new cards yet|[0-9]+ new cards? arrived)'; tap 'OK'; again; see '76 new'; net disable none
tap 'Start: 5 cards'; tap 'I have a guess'; press 0.25; see '✓ 0\.25 .*'; tap 'Next card'; tap 'I have a guess'; press 3; see '✗ 3 .*'; tap '‹ Home'; see '1 to write, 74 new'; pic old
adb install -r dist/CodeCards-0.5.apk || F=1; version; start; see '1 to write, 74 new'; see 'Start Tidyverse: 5 cards'; pic updated
tap 'Look up.*'; see 'Share within a store.*to write'; see 'One row per what\?.*back tomorrow'; back
for s in 'SQL 15' 'DAX 24' 'ggplot2 18' 'Tidymodels 16'; do tap "${s% *}"; see "${s#* } new"; done; again; see 'Start Tidymodels: 5 cards'; tap 'Tidyverse'; see '1 to write, 74 new'
tap 'Start Tidyverse: 5 cards'; see 'Write it: each sale.s share of its store'; tap 'group_by\(store\)'; tap '(?s).*amount / sum\(amount\).*'; see '✓ group_by\(\) comes first.*'; tap 'Next card'; see '.*[?]'; tap '‹ Home'; see '74 new'
[ $F = 0 ] && echo "UPDATE PASSED" || echo "UPDATE FAILED"; exit $F
