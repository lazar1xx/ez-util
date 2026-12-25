#!/usr/bin/env bash
# Waits for the Windows results of the current commit, then prints the three reports.
# Usage: tools/ci-results.sh [minutes to wait, default 9]
# Reports and screenshots land in /tmp/ci/server, /tmp/ci/win11 and /tmp/ci/server22.
set -u
want=$(git rev-parse HEAD); end=$(( $(date +%s) + ${1:-9} * 60 )); status=0
for name in server win11 server22; do
  dir=/tmp/ci/$name; found=no
  while :; do
    rm -rf "$dir"; mkdir -p "$dir"
    if git fetch -q origin "ci-results-$name" 2>/dev/null; then
      git archive FETCH_HEAD | tar -x -C "$dir"
      [ "$(cat "$dir/commit.txt" 2>/dev/null)" = "$want" ] && { found=yes; break; }
    fi
    [ "$(date +%s)" -ge "$end" ] && break
    sleep 15
  done
  echo "=== $name"
  if [ $found = yes ]; then cat "$dir/report.txt"; ls "$dir/screens" 2>/dev/null; [ "$(cat "$dir/result.txt")" = success ] || status=1
  else echo "No result for $want yet. Run this again, or check: gh api repos/{owner}/{repo}/actions/runs"; status=2; fi
done
exit $status
