#!/bin/bash
# Every FoldCore unit test, in Release, as three processes side by side: the two slow classes on their own, then all
# the rest. (swift test --parallel starts a process per test, and DifficultyTests would redo its four-minute shared
# analysis in each one.) --skip is the exact complement of the two --filter runs, so no test can fall between them.
set -uo pipefail
cd "$(dirname "$0")/../../Packages/FoldCore" || exit 1
FLAGS=(-c release -Xswiftc -enable-testing)   # -enable-testing: @testable imports in Release
swift build --build-tests "${FLAGS[@]}" || exit 1

LOGS=$(mktemp -d)
start() { name=$1; shift; swift test --skip-build --ignore-lock "${FLAGS[@]}" "$@" > "$LOGS/$name" 2>&1 & }
start difficulty --filter '\.DifficultyTests/'; a=$!
start plan --filter '\.UIPlanTests/'; b=$!
start rest --skip '\.DifficultyTests/' --skip '\.UIPlanTests/'; c=$!
status=0
wait $a || status=1
wait $b || status=1
wait $c || status=1

for name in difficulty plan rest; do
  echo "== $name"
  if [ $status = 0 ]; then grep -E "' skipped \(" "$LOGS/$name"; grep "Executed" "$LOGS/$name" | tail -1; else cat "$LOGS/$name"; fi
done
rm -rf "$LOGS"
exit $status
