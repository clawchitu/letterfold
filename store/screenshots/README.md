# Screenshots (renders live outside git)

Rendered PNGs: `~/.tomo/workspace/tmp/lf-store/shots/<zh-Hans|en|ja|ko>/iphone69[-captioned]/NN-*.png` (01–07 in all four locales; 06, 08 and 09 of 1.2: `~/.tomo/workspace/tmp/lf-12rel/store/`)
(PNGs are git-ignored here to keep the repo small. Copy them in when uploading.)

| # | file | moment | how it is launched (simctl launch args) |
|---|---|---|---|
| 1 | 01-cover | the book cover, 「折」 folding | `-screen cover -fold.doneIDs "()"` |
| 2 | 02-stand | 2-1 「立」 at 90°: the page stands, a paper stair | `-startLevel 6 -startAngle 90 -noSlips YES -noOpener YES` |
| 3 | 03-opener | chapter opener 「三 · 影」 | `-resetProgress YES -noSlips YES -startLevel 14 -openerHold YES` (≈2 s) |
| 4 | 04-shadow | 3-1 at 125°, lamp behind the page, stone's shadow | `-startLevel 14 -startAngle 125 -noSlips YES -noOpener YES` |
| 5 | 05-crane-slip | Objects, the 「纸鹤」 slip pulled out | `-screen objects -fold.doneIDs (…66 ids) -fold.slipsSeen (…) -openSlip crane` |
| 6 | 06-map | 卷五 map, ch. 17–19 delivered, ch. 20 「寄」 in progress (2/7); a date outside the Christmas card's season | `-screen map -today 2027-03-01 -cardOffer NO -fold.doneIDs (… + ch. 17–19, near20, under20) -fold.slipsSeen (…) -noOpener YES -noSlips YES` |
| 7 | 07-letter | 「左岸来信」 (optional 7th) | `-screen letter -fold.doneIDs (…)` |
| 8 | 08-reply | 17-5 at 100°: she walks on the standing page | `-startLevel 101 -replayTo 13 -startAngle 100 -noSlips YES -noOpener YES -cardOffer NO -fold.doneIDs (… + turn17, ride17, shut17, over17)` |
| 9 | 09-twice | 20-5 at 110°: all three pages, before the letter is folded twice | `-startLevel 118 -replayTo 13 -startAngle 110 -noSlips YES -noOpener YES -cardOffer NO -fold.doneIDs (… + ch. 17–19, near20, under20, before20, block20)` |

In the store since 1.2, in this order: 01, 02, 03, 04, 08, 09, 05, 06, 07 (all captioned). 1.2 re-shot 06 and added 08 and 09, in all four languages. `-today` and `-cardOffer` work in Debug builds only.

Size: iPhone 6.9" 1320×2868 (iPhone 17 Pro Max sim, iOS 27.0). 1.0 is iPhone only: no iPad screenshots.
Status bar overridden to 9:41 / full. Re-shoot: `store/tools/final.sh <UDID> iphone69 ["zh-Hans en ja ko"] ["06-map …"]` then
`venv/bin/python store/tools/caption.py <shots dir>` (needs Pillow).

