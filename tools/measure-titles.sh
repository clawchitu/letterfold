#!/bin/sh
# On a Mac: measures the letters of the level titles' fonts anew, into the width table that TitleFitTests works from on Linux
# (Packages/FoldCore/Tests/FoldCoreTests/Fixtures/title-widths.json). Needed when a title has a character the table lacks, or the
# system's fonts have changed; not for a new or changed sentence.
set -e
cd "$(dirname "$0")/../Packages/FoldCore"
LF_MEASURE_TITLES=1 swift test --filter 'TitleTruthTests/testTheTableIsWhatTheFontsMeasure'
