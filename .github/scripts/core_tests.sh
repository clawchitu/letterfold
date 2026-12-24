#!/bin/bash
# Every FoldCore unit test, in Release, as processes side by side: each slow class on its own, then all the rest.
# (swift test --parallel starts a process per test, and DifficultyTests would redo its four-minute shared analysis in
# each one.) --skip is the exact complement of the --filter runs, so no test can fall between them.
# Runs on macOS and on Linux; Linux has no AVFoundation, so the tests that need it are named at the end.
set -uo pipefail
cd "$(dirname "$0")/../../Packages/FoldCore" || exit 1
FLAGS=(-c release -Xswiftc -enable-testing)   # -enable-testing: @testable imports in Release
SLOW=(DifficultyTests UIPlanTests SolverEngineParityTests)
swift --version 2>&1 | grep version
swift build --build-tests "${FLAGS[@]}" || exit 1

LOGS=$(mktemp -d)
names=() pids=() skips=()
start() { names+=("$1"); swift test --skip-build --ignore-lock "${FLAGS[@]}" "${@:2}" > "$LOGS/$1" 2>&1 & pids+=($!); }
for class in "${SLOW[@]}"; do
  grep -rqE "class $class\b" Tests || continue      # not on this branch
  start "$class" --filter "\.$class/"
  skips+=(--skip "\.$class/")
done
start rest "${skips[@]}"

status=0 total=0
for i in "${!pids[@]}"; do
  code=0; wait "${pids[$i]}" || code=$?
  log="$LOGS/${names[$i]}"
  echo "== ${names[$i]}"
  if [ $code != 0 ]; then status=1; cat "$log"; continue; fi
  grep -E "' skipped \(|Test skipped" "$log"   # and why
  last=$(grep "Executed" "$log" | tail -1); echo "$last"
  n=$(sed -E 's/.*Executed ([0-9]+) tests?.*/\1/' <<< "$last"); total=$((total + ${n:-0}))
  if [ "${n:-0}" = 0 ]; then echo "no test ran"; status=1; fi
done
echo "== $total tests ran on $(uname -s)"
if [ "$(uname -s)" != Darwin ]; then
  echo "left out here (they need AVFoundation):"
  for f in $(grep -rlE '^#if canImport\(AVFoundation\)' Tests); do
    grep -oE 'func test[A-Za-z0-9_]+' "$f" | sed "s|func |  $(basename "$f" .swift)/|"
  done
fi
rm -rf "$LOGS"
exit $status
