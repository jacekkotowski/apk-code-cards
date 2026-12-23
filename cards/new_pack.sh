#!/bin/bash
# Prepares an empty pack for an idea and prints its first free card id.   bash cards/new_pack.sh <idea number>
set -e
cd "$(dirname "$0")"; N="idea-$1"; [[ "$1" =~ ^[0-9]+$ ]] || { echo "the idea number must be a number" >&2; exit 1; }
[ ! -e "$N" ] || { echo "$N exists already" >&2; exit 1; }
LAST=$(ls */tv-*.json | sed 's/.*tv-0*\([0-9]*\)\.json/\1/' | sort -n | tail -1)
mkdir "$N"; printf '{\n  "id": "%s",\n  "lang": "R",\n  "title": "Idea %s"\n}\n' "$N" "$1" > "$N/pack.json"
printf 'tv-%03d\n' $((LAST + 1))
