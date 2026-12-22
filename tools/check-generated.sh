#!/bin/sh
# What tools/sync-from-proto.sh writes (levels.json, the string catalogs, the trace fixtures) is what the fold-proto commit in
# tools/proto.lock produces: made again in a temporary copy, and compared. Changes nothing, here or in the prototype.
# usage: tools/check-generated.sh [path-to-a-fold-proto-clone]   any clone that has the commit; what it has checked out does not matter
set -e
PROTO="${1:-$HOME/code/fold-proto}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SHA="$(sed -n 's/^sha=//p' "$HERE/tools/proto.lock")"
die() { echo "check-generated: $*" >&2; exit 1; }
git -C "$PROTO" cat-file -e "$SHA^{commit}" 2>/dev/null || die "$PROTO does not have $SHA (tools/proto.lock): fetch it, or pass another clone"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
git clone -q --shared --no-checkout "$PROTO" "$TMP/proto"
git -C "$TMP/proto" checkout -q --detach "$SHA"

FILES="tools/proto.lock
Packages/FoldCore/Sources/FoldCore/Resources/levels.json
Packages/FoldCore/Tests/FoldCoreTests/Fixtures/traces
App/Resources/Localizable.xcstrings
App/Resources/Levels.xcstrings
App/Resources/InfoPlist.xcstrings"
mkdir -p "$TMP/native/Packages/FoldCore/Sources/FoldCore/Resources" "$TMP/native/App/Resources"
cp -R "$HERE/tools" "$TMP/native/tools"
# make-strings.js also reads the catalogs that are there: the few texts fold-proto has lost (its LEVEL_KEEP and LEVEL_DUP) live on only
# in them. So for the catalogs this checks that a sync changes nothing.
cp "$HERE"/App/Resources/*.xcstrings "$TMP/native/App/Resources/"
"$TMP/native/tools/sync-from-proto.sh" "$TMP/proto" > "$TMP/log" 2>&1 || { cat "$TMP/log" >&2; die "the sync failed"; }

stale=0
for f in $FILES; do
  diff -r "$TMP/native/$f" "$HERE/$f" > "$TMP/diff" && continue
  stale=1; echo "$f is not what fold-proto $SHA produces (< it, > here):"; cut -c1-200 "$TMP/diff" | head -20
done
[ $stale = 0 ] || die "run tools/sync-from-proto.sh with a checkout of $SHA, and commit what it writes"
echo "generated files match fold-proto $SHA"
