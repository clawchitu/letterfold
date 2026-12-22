#!/bin/sh
# Pull levels, strings and engine traces from the web prototype (the single source of truth): levels.json, Localizable, Levels
# and InfoPlist .xcstrings, the fixtures of TraceReplayTests. The Christmas card has its own (tools/sync-xmas.sh).
# usage: tools/sync-from-proto.sh [path-to-fold-proto]
# tools/proto.lock says which commit and up to which chapter; a checkout at any other commit is refused.
#   LF_MAX_CHAPTER=17   bring in chapters up to 17, and write that to the lock (never fewer than the lock has)
#   LF_UPDATE_LOCK=1    take the checkout's commit, and write it to the lock
set -e
PROTO="${1:-$HOME/code/fold-proto}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
LOCK="$HERE/tools/proto.lock"
RES="$HERE/Packages/FoldCore/Sources/FoldCore/Resources"
TRACES="$HERE/Packages/FoldCore/Tests/FoldCoreTests/Fixtures/traces"
die() { echo "sync-from-proto: $*" >&2; exit 1; }
locked() { sed -n "s/^$1=//p" "$LOCK"; }

SHA="$(git -C "$PROTO" rev-parse HEAD)" || die "$PROTO is not a git checkout"
[ -z "$(git -C "$PROTO" status --porcelain --untracked-files=no)" ] || die "$PROTO has uncommitted changes: commit them first, the lock names a commit"
if [ "$SHA" != "$(locked sha)" ] && [ "$LF_UPDATE_LOCK" != 1 ]; then
  die "$PROTO is at $SHA, tools/proto.lock wants $(locked sha) (branch $(locked branch)). Pass a checkout of that commit, or set LF_UPDATE_LOCK=1 to move the lock"
fi
MAX="${LF_MAX_CHAPTER:-$(locked max_chapter)}"
case "$MAX" in ''|*[!0-9]*) die "LF_MAX_CHAPTER must be a chapter number, not '$MAX'" ;; esac
[ "$MAX" -ge "$(locked max_chapter)" ] || die "LF_MAX_CHAPTER=$MAX would drop chapters: the lock has $(locked max_chapter)"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
node "$PROTO/tools/export.js" "$TMP"
node "$HERE/tools/level-extras.js" "$PROTO" "$TMP/levels.json" "$MAX"
# what the prototype's engine did, for TraceReplayTests: every volume, whatever chapter levels.json ends at (a trajectory carries its
# level), and which chapter each level is in, so the test can leave out the chapters FoldGame does not play yet
node "$PROTO/tools/trace.js" "$TMP/traces"
node -e 'const [, tools, proto] = process.argv, { chapterOf } = require(tools + "/chapters.js");
  console.log(JSON.stringify(Object.fromEntries(require(proto + "/levels.js").map((lv, i) => [lv.id, chapterOf(lv, i)])), null, 1));' \
  "$HERE/tools" "$(cd "$PROTO" && pwd)" > "$TMP/traces/chapters.json"
# all of it could be made: now write it
node "$HERE/tools/make-strings.js" "$TMP/strings.json" "$PROTO" "$MAX"
node "$HERE/tools/lint-strings.js"
cp "$TMP/levels.json" "$RES/levels.json"
mkdir -p "$TRACES"
cp "$TMP"/traces/*.jsonl "$TMP/traces/chapters.json" "$TRACES/"
BRANCH="$(git -C "$PROTO" symbolic-ref --short -q HEAD || locked branch)"
printf 'repo=clawchitu/fold-proto\nbranch=%s\nsha=%s\nmax_chapter=%s\n' "$BRANCH" "$SHA" "$MAX" > "$LOCK"
