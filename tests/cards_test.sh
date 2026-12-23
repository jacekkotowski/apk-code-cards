#!/bin/bash
# The packs in the app must be exactly what running the cards gives now, and every bad card must be refused for its reason.
cd "$(dirname "$0")/.."; T=$(mktemp -d); F=0
for d in cards/*/; do n=$(basename "$d")
  Rscript cards/run.R "cards/$n" "$T/$n.json" || F=1
  cmp "$T/$n.json" "app/assets/packs/$n.json" || { echo "$n: the pack in the app is not what the code gives; run: Rscript cards/run.R cards/$n app/assets/packs/$n.json"; F=1; }
done
for d in tests/bad/*/; do
  if Rscript cards/run.R "$d" "$T/bad.json" > "$T/log" 2>&1; then echo "$d was accepted"; F=1
  elif ! grep -qF "$(cat "$d/reason.txt")" "$T/log"; then echo "$d was refused for another reason:"; cat "$T/log"; F=1; else K=$((K+1)); fi
done
echo "bad cards refused: $K"; rm -rf "$T"; exit $F
