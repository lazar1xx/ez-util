#!/usr/bin/env bash
# Joins the parts of one test run into one report for each machine, and pushes it to ci-results-<machine>.
# Runs in GitHub Actions only. Usage: tools/ci-save.sh <folder with server.app, win11.app and so on>
set -euo pipefail
parts=$(cd "$1" && pwd); failed=0
for name in server win11 server22; do
  want="app leftovers"
  [ $name != server ] && want="$want edge"
  if [ "${SLOW:-false}" = true ]; then
    want="$want slow-repairs slow-updates"
    [ $name = win11 ] && want="$want slow-apps"
  fi
  out=$(mktemp -d); bad=0
  for part in $want; do
    from="$parts/$name.$part"
    echo "--- $part" >> "$out/report.txt"
    if [ ! -f "$from/report.txt" ]; then
      echo "      - this part ended without a report" >> "$out/report.txt"; bad=$((bad + 1)); continue
    fi
    # The last line of a part becomes "PART", so only the whole report has a RESULT.
    tr -d '\r' < "$from/report.txt" | sed 's/^RESULT  /PART  /' >> "$out/report.txt"
    grep -q '^RESULT  all checks passed' <(tr -d '\r' < "$from/report.txt") || bad=$((bad + 1))
    for item in "$from"/*; do
      [ "$(basename "$item")" = report.txt ] || cp -rn "$item" "$out/"
    done
  done
  if [ $bad = 0 ]; then echo "RESULT  all checks passed" >> "$out/report.txt"; echo success > "$out/result.txt"
  else echo "RESULT  $bad parts failed" >> "$out/report.txt"; echo failure > "$out/result.txt"; failed=1; fi
  echo "$GITHUB_SHA" > "$out/commit.txt"
  echo "=== $name"; cat "$out/report.txt"
  cd "$out"
  git init -q && git checkout -q -b "ci-results-$name"
  git config user.name "ez-util-ci"
  git config user.email "ci@users.noreply.github.com"
  git add -A && git commit -qm "Results for $GITHUB_SHA"
  git push -qf "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "ci-results-$name"
done
exit $failed
