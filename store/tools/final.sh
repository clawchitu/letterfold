#!/bin/zsh
# final.sh UDID DEVICE_DIR [LANGS] [SHOTS] — shoots the store set on MY sim (by UDID)
#   LANGS default "zh-Hans en ja ko"; SHOTS default all nine, e.g. "06-map" to re-shoot one
U=$1; DEV=$2; LANGS=(${=${3:-zh-Hans en ja ko}}); ONLY=(${=${4:-01-cover 02-stand 03-opener 04-shadow 05-crane-slip 06-map 07-letter 08-reply 09-twice}})
B=~/.tomo/workspace/tmp/lf-store; S=${0:A:h}/shoot.sh; mkdir -p $B/raw
SL="(stone,door,ink,tab,shadow,press,ride,glue,turn,wet,lamp,gate,roll,crane,fro)"
# volumes 1–4, whole (06, 08, 09)
V16="bridge,facing,back,key,ink,stand,twoBridges,standClose,doorBridge,inkBridge,inkTwice,crease,rightBank,shadow,press,lock,ride,rideBack,lamp,twoShades,bridgeShade,inkShore,stoneRain,shadeDoor,twoFigures,glue,lend,bridgeGlue,oldHome,ferry,twiceClosed,twoLamps,darkBack,darkDoor,darkInk,turn,overleaf,twoFaces,inlay,bleed,pressedFlower,lastPage,wet,print,ring,spoiled,pocket,through,leftLamp,lift,banks,gate,taken,twolamps,roll,twice,jump,hold,late,order,settle,crane,land,cross,ground,soak,over,fro,still,hover,past,park,home,hole,return,drop,twofold,ice,thaw,shade,crack,take,slide,aim,brake,pave,mirror,bend,glued,slide15,take15,spring,hole16,look,take16,river"
V17="$V16,turn17,ride17,shut17,over17"; V19="$V17,kept17,ferry18,swap18,odd18,brake18,look18,wax19,pass19,dark19,once19,roof19,far19,carry19"
DONE="(${V16%%,over,*})"   # up to ch. 10 (05, 07)
# 06-map: 卷五 with ch. 17–19 delivered and ch. 20 「寄」 under way (two of seven); on a day the Christmas card is not on the map
MAPSL="(stone,door,ink,tab,shadow,press,ride,glue,turn,wet,lamp,gate,roll,crane,fro,trifold,ice,slide,spring,reply,ferry,wax,send)"
want() { (( ${ONLY[(Ie)$1]} )) }
for L in $LANGS; do
  O=$B/shots/$L/$DEV; mkdir -p $O
  xcrun simctl terminate $U com.haoqianglyu.letterfold 2>/dev/null; xcrun simctl spawn $U defaults delete com.haoqianglyu.letterfold 2>/dev/null
  want 01-cover && $S $U 01-cover 7 $L -screen cover -fold.doneIDs "()"
  want 02-stand && $S $U 02-stand 5 $L -startLevel 6 -startAngle 90 -noSlips YES -noOpener YES
  xcrun simctl spawn $U defaults delete com.haoqianglyu.letterfold 2>/dev/null
  want 03-opener && $S $U 03-opener 1.8 $L -resetProgress YES -noSlips YES -startLevel 14 -openerHold YES
  want 04-shadow && $S $U 04-shadow 5 $L -startLevel 14 -startAngle 125 -noSlips YES -noOpener YES
  want 05-crane-slip && $S $U 05-crane-slip 4 $L -screen objects -fold.doneIDs "$DONE" -fold.slipsSeen "$SL" -openSlip crane
  want 06-map && $S $U 06-map 9 $L -screen map -today 2027-03-01 -cardOffer NO -fold.doneIDs "($V19,near20,under20)" -fold.slipsSeen "$MAPSL" -noOpener YES -noSlips YES
  want 08-reply && $S $U 08-reply 9 $L -startLevel 101 -replayTo 13 -startAngle 100 -noSlips YES -noOpener YES -cardOffer NO -fold.doneIDs "($V17)"
  want 09-twice && $S $U 09-twice 9 $L -startLevel 118 -replayTo 13 -startAngle 110 -noSlips YES -noOpener YES -cardOffer NO -fold.doneIDs "($V19,near20,under20,before20,block20)"
  want 07-letter && $S $U 07-letter 5 $L -screen letter -fold.doneIDs "$DONE"
  for f in $ONLY; do mv $B/raw/$f.png $O/$f.png; done
done
