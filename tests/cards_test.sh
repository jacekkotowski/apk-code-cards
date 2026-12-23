#!/bin/bash
# The packs in feed/ (what the installed app downloads) must be exactly what running the cards gives now, and every bad card must be refused for its reason.
cd "$(dirname "$0")/.."; T=$(mktemp -d); F=0
for d in cards/*/; do n=$(basename "$d")
  Rscript cards/run.R "cards/$n" "$T/$n.json" || F=1
  cmp "$T/$n.json" "feed/$n.json" || { echo "$n: the pack in feed/ is not what the code gives; run: bash cards/feed.sh"; F=1; }
done
node cards/feed_index.js check || F=1
for d in tests/bad/*/; do
  if Rscript cards/run.R "$d" "$T/bad.json" > "$T/log" 2>&1; then echo "$d was accepted"; F=1
  elif ! grep -qF "$(cat "$d/reason.txt")" "$T/log"; then echo "$d was refused for another reason:"; cat "$T/log"; F=1; else K=$((K+1)); fi
done
# "keep": a good card beside a refused one is still written, and only it.
mkdir "$T/mix"; cp cards/tidyverse-1/pack.json cards/tidyverse-1/tv-001.json "$T/mix/"; sed 's/"tv-004"/"tv-002"/; s/"answer": "[^"]*"/"answer": "nothing_here"/' cards/tidyverse-1/tv-004.json > "$T/mix/tv-002.json"
if Rscript cards/run.R "$T/mix" "$T/mix.out" > "$T/log" 2>&1 || [ -e "$T/mix.out" ]; then echo "without keep a mixed folder was accepted"; F=1; fi
Rscript cards/run.R "$T/mix" "$T/mix.out" keep > "$T/log" 2>&1 && grep -q '  tv-002: ' "$T/log" && [ "$(grep -o '"id": "tv-[0-9]*"' "$T/mix.out")" = '"id": "tv-001"' ] && echo "keep: the good card stayed, the bad one went" || { echo "keep failed"; cat "$T/log"; F=1; }
echo "bad cards refused: $K"; rm -rf "$T"; exit $F
