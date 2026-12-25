#!/usr/bin/env bash
# Saves a 1040 x 700 picture of every approved screen to /tmp/mockup, to compare with the real app.
set -u
out=/tmp/mockup; mkdir -p "$out"; page="file://$(cd "$(dirname "$0")/.." && pwd)/design/mockup.html"
chrome=${CHROME_PATH:-google-chrome}   # four pictures at a time, each with its own profile
shot() { "$chrome" --headless --no-sandbox --user-data-dir="$(mktemp -d)" --hide-scrollbars --window-size=1040,700 --virtual-time-budget=3000 --screenshot="$out/$1.png" "$page?$2" >/dev/null 2>&1 & while [ "$(jobs -rp | wc -l)" -ge 4 ]; do wait -n; done; }
for t in dark light; do
  for s in Start Optimize Debloat Cleanup Fix-it Apps Myths Guides Review Working Finished; do shot "$t-$s" "theme=$t&screen=$s"; done
  shot "$t-Safe" "theme=$t&screen=Optimize&mode=Safe"
  shot "$t-Debloat-Useful" "theme=$t&screen=Debloat&list=2"
  shot "$t-Fix-it-Back" "theme=$t&screen=Fix-it&list=2"
  shot "$t-NoRestorePoint" "theme=$t&screen=No%20restore%20point"
  shot "$t-FinishedProblem" "theme=$t&screen=Finished&issue=yes"
  for g in Performance Privacy Updates "Slow PCs" Unproven; do shot "$t-Custom-${g// /}" "theme=$t&screen=Optimize&mode=Custom&group=${g// /%20}"; done
  shot "$t-CustomDefault" "theme=$t&screen=Optimize&mode=Custom&way=Windows%20default"
done
wait
echo "$(ls "$out" | wc -l) pictures in $out"
