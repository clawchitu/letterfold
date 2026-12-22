// The Christmas card's words, for tools/make-xmas.js -> App/Resources/Xmas.xcstrings. While the card is open L10n.t(key) reads
// `xmas.<key>` first, so an entry named like one of the book's keys (`kind.I`) says it the card's way.
// `web`: the app's key <- the web card's key (i18n.js). `ui`: words only the app needs, [zh, en, ja, ko]. ja / ko: TODO-native-check.
module.exports = {
  web: {
    'title': 'title', 'sub': 'sub', 'poem': ['card1', 'card2', 'card3'], 'open': 'start', 'closeCard': 'close', 'openCard': 'open',
    'next': 'next', 'count': 'count', 'ending': 'end', 'endingLabel': 'picture', 'wish': 'wish', 'gift': 'gift', 'again': 'replay',
    'demoDrag': 'demoDrag', 'demoStill': 'demoStill', 'demoTap': 'demoTap', 'saidWin': 'saidWin', 'crease': 'crease', 'noWay': 'noWay',
    // the book's words, said the card's way
    'restart': 'again', 'closed.caption': 'saidWin', 'crushed': 'crushed', 'no.step': 'noStep', 'no.gap': 'noStep', 'no.edge': 'noStep', 'no.stone': 'noStep', 'no.crease': 'crease',
    'guide.close': 'hintClose', 'guide.open': 'hintOpen', 'guide.walk': 'hintWalk',
    'closeAll': 'close', 'openAll': 'open', 'book.closed': 'saidShut', 'book.opened': 'saidOpen',
    'kind.I': 'snow', 'kind.i': 'snow', 'noun.I': 'snow', 'noun.i': 'snow', 'kind..': 'paper', 'kind.-': 'gap', 'kind.x': 'stone', 'kind.figure': 'her', 'hereYou': 'you',
    'fallsHere': 'under', 'crushedHere': 'under', 'restartLabel': 'again', 'closeAllLabel': 'hintClose', 'openAllLabel': 'hintOpen',
    'page.fixed': 'left', 'page.folding': 'right',
  },
  ui: {
    'coverLabel': ['一张深蓝色的圣诞卡，封面上画着半棵雪白的树', 'A deep blue Christmas card with half a snow-white tree on its cover', '紺色のクリスマスカード。表に、雪の白い木が半分だけ描かれている', '짙은 파란 크리스마스카드. 표지에 눈처럼 흰 나무가 반만 그려져 있어요'],
    'nav.bookLabel': ['回到书', 'Back to the book', '本へ戻る', '책으로 돌아가기'],
    'intro': ['{name}。{line}你在{you}，她在{goal}。', '{name}. {line} You are at {you}; she is at {goal}.', '{name}。{line}きみは{you}、彼女は{goal}。', '{name}. {line} 당신은 {you}, 그녀는 {goal}에 있어요.'],
    'paper.card': ['深蓝的卡纸，白的是雪。', 'Deep blue card; the white is snow.', '紺色のカード。白いのは雪。', '짙은 파란 카드, 흰 것은 눈이에요.'],
    'gridLabel': ['卡片：第1到4列是左页，第5到8列是右页', 'The card: columns 1 to 4 are the left page, 5 to 8 the right page', 'カード：1〜4列が左ページ、5〜8列が右ページ', '카드: 1~4열은 왼쪽 페이지, 5~8열은 오른쪽 페이지'],
    'book.open': ['卡打开，{a}°', 'card open, {a}°', 'カードがひらいて{a}°', '카드가 {a}° 열렸어요'],
    'inkBled': ['雪铺开了一圈', 'the snow spread one ring', '雪がひとまわり広がった', '눈이 한 겹 번졌어요'],
    'inkPrinted': ['雪印到了对面', 'the snow printed across', '雪が向かいに写った', '눈이 맞은편에 찍혔어요'],
    'inkPrints': ['合上，雪会印到对面', 'closing prints the snow across', '閉じると、雪が向かいに写る', '닫으면 눈이 맞은편에 찍혀요'],
    'reach.more': ['多了几格能走，还走不到她', 'more squares are within reach, but not her yet', '歩けるマスが増えた。彼女にはまだ届かない', '갈 수 있는 칸이 늘었지만 아직 그녀에게는 못 가요'],
    'guide.walkTo': ['走到{pos}', 'Walk to {pos}', '{pos}まで歩く', '{pos}까지 걸어가요'],
    'guide.off': ['离开了这条路。撤销，或重来，再跟着走。', 'Off the way: undo, or start over, to follow it again', 'この道から外れた。元に戻すか、やり直す', '길에서 벗어났어요. 되돌리거나 다시 시작해요'],
    'stoneShadow': ['合上会压到{col}', 'closing lands it on {col}', '閉じると{col}に重なる', '닫으면 {col} 위에 놓여요'],
    'restarted': ['重来了。你在{pos}，撤销可以回到刚才', 'Started over. You are at {pos}; undo to go back', 'やり直した。今は{pos}。元に戻すこともできる', '다시 시작했어요. 지금 {pos}, 되돌릴 수 있어요'],
    'undone': ['已撤销。你在{pos}', 'Undone. You are at {pos}', '元に戻した。{pos}にいる', '되돌렸어요. 지금 {pos}'],
    'fold.page': ['卡片的开合', 'The card’s fold', 'カードの開閉', '카드 여닫기'],
    'fold.pageHint': ['上下轻扫：打开或合上', 'Swipe up to open, down to close', '上下にスワイプしてひらく・閉じる', '위아래로 쓸어 열고 닫아요'],
    'restartHint': ['回到这一页的开头，撤销可以回来', 'Back to how this page began; undo brings you back', 'このページのはじめに戻る。元に戻すこともできる', '이 페이지의 처음으로. 되돌릴 수 있어요'],
    'where': ['你在{pos}，{page}。能走：{ways}。{goal}', 'You are at {pos}, {page}. You can go: {ways}. {goal}.', '{pos}、{page}。行ける方向：{ways}。{goal}', '지금 {pos}, {page}. 갈 수 있는 곳: {ways}. {goal}'],
  },
};
