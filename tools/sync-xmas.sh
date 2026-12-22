#!/bin/sh
# Pull the Christmas card's four boards and its words from the web prototype (branch xmas-half-tree).
# usage: tools/sync-xmas.sh [path-to-fold-proto]  (then xcodegen generate if XmasPlan.swift is new)
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
node "$HERE/tools/make-xmas.js" "${1:-$HOME/code/fold-proto-xmas}"
node "$HERE/tools/lint-strings.js"
# the UI test's plan is written from the new solutions
cd "$HERE/Packages/FoldCore" && LF_WRITE_PLAN=1 swift test --filter XmasTests
