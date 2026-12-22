// The Christmas card's words: [zh, en, ja, ko]. tools/make-xmas.js writes them to App/Resources/Xmas.xcstrings; a key the web
// prototype has too (i18n.js, `xmas.*`) takes the web's words. While the card is open L10n.t(key) reads `xmas.<key>` first, so an
// entry named like one of the book's keys (`xmas.kind.I`) says it the card's way. ja / ko: TODO-native-check.
module.exports = {
  // drafts of the web's level texts, used until it has them: name, line, hint
  levels: {
    fold: [['合', '她在对面。把卡合上。', '合上，两页贴在一起，走过去。'], ['Close', 'She is across the fold. Close the card.', 'Close the card: the two pages touch. Walk over.'],
      ['閉じる', '彼女は向こう側に。カードを閉じて。', '閉じると二つの頁が重なる。歩いて渡ろう。'], ['덮기', '그녀는 건너편에 있어요. 카드를 덮어요.', '덮으면 두 면이 맞닿아요. 걸어서 건너요.']],
    snow: [['雪', '合上，雪也落在那一页。', '合一次，雪印到对面，雪上能走。'], ['Snow', 'Close it, and it snows over there too.', 'Each close prints the snow across. You can walk on snow.'],
      ['雪', '閉じれば、雪は向こうの頁にも。', '一度閉じると雪が写る。雪の上は歩ける。'], ['눈', '덮으면 눈이 저쪽 면에도 내려요.', '한 번 덮으면 눈이 건너편에 찍혀요. 눈 위는 걸을 수 있어요.']],
    again: [['再下一场', '再合一次，雪又铺开一圈。', '合两次。合上时别站在石头正对面。'], ['Once More', 'Close it again: the snow spreads.', 'Close it twice. Don’t stand facing the stone when you do.'],
      ['もう一度', 'もう一度閉じると、雪がひとまわり広がる。', '二度閉じよう。閉じるとき石の真向かいに立たないで。'], ['한 번 더', '다시 덮으면 눈이 한 바퀴 더 번져요.', '두 번 덮어요. 덮을 때 돌 맞은편에 서 있지 마세요.']],
    tree: [['半棵树', '树我只画了一半。', '合两次，树长到她的灯下。一层一层绕上去。'], ['Half a Tree', 'I only drew half the tree.', 'Close it twice and the tree reaches her lamp. Wind your way up.'],
      ['半分の木', '木は半分だけ描いた。', '二度閉じると、木は彼女の灯に届く。一段ずつ巻くように登ろう。'], ['반쪽 나무', '나무는 반만 그렸어요.', '두 번 덮으면 나무가 그녀의 등불에 닿아요. 한 층씩 돌아 올라가요.']],
  },
  ui: {
    'title': ['半棵树', 'Half a Tree', '半分の木', '반쪽 나무'],
    'poem': ['下雪了。\n雪落在这一页，合上，也落在你那一页。\n树我只画了一半。', 'It is snowing.\nSnow falls on this page. Close it, and it falls on yours.\nI only drew half the tree.',
      '雪が降った。\nこの頁に降る雪は、閉じれば、あなたの頁にも降る。\n木は半分だけ描いた。', '눈이 와요.\n이 면에 내린 눈은, 덮으면 당신의 면에도 내려요.\n나무는 반만 그렸어요.'],
    'open': ['打开', 'Open', '開く', '열기'],
    'coverLabel': ['一张夜蓝色的圣诞卡，折痕左边画着半棵雪白的树', 'A night-blue Christmas card with half a snow-white tree drawn left of the fold', '夜の青のクリスマスカード。折り目の左に、雪の白い木が半分だけ描かれている', '밤처럼 푸른 크리스마스카드. 접힌 선 왼쪽에 눈처럼 흰 나무가 반만 그려져 있어요'],
    'back': ['回到书', 'Back to the book', '本へ戻る', '책으로 돌아가기'],
    'caption': ['走到了。', 'You made it across.', '渡れた。', '건너왔어요.'],
    'ending': ['另一半，在你那边。', 'The other half is on your side.', 'もう半分は、あなたのところに。', '나머지 반은, 당신 쪽에 있어요.'],
    'endingLabel': ['一整棵雪白的树跨在折痕上，树顶是她的灯。你走过的红线绕在树上，在树顶打了一个结。', 'A whole snow-white tree across the fold, her lamp at the top. The red thread you walked winds round it as a ribbon, knotted at the top.',
      '折り目をまたぐ、まるごと一本の白い木。てっぺんには彼女の灯。あなたが歩いた赤い糸がリボンになって木に巻かれ、てっぺんで結ばれている。', '접힌 선에 걸친 온전한 흰 나무, 꼭대기에는 그녀의 등불. 당신이 걸어온 붉은 실이 리본이 되어 나무를 감고 꼭대기에서 매듭지어졌어요.'],
    'again': ['再走一遍', 'Play it again', 'もう一度歩く', '다시 걷기'],
    // the book's words, said the card's way
    'closed.caption': ['走到了。', 'You made it across.', '渡れた。', '건너왔어요.'],
    'nav.bookLabel': ['回到书', 'Back to the book', '本へ戻る', '책으로 돌아가기'],
    'intro': ['{name}。{line}你在{you}，她在{goal}。卡是打开的。', '{name}. {line} You are at {you}; she is at {goal}. The card is open.', '{name}。{line}あなたは{you}、彼女は{goal}。カードは開いている。', '{name}. {line} 당신은 {you}, 그녀는 {goal}에 있어요. 카드는 펼쳐져 있어요.'],
    'paper.card': ['夜蓝色的纸，白的是雪。', 'Night-blue paper; the white is snow.', '夜の青の紙。白いのは雪。', '밤처럼 푸른 종이, 흰 것은 눈이에요.'],
    'kind.I': ['雪，每合一次铺开一圈', 'snow, spreads a ring each close', '雪、閉じるたびにひとまわり広がる', '눈, 덮을 때마다 한 바퀴 번져요'],
    'kind.i': ['雪', 'snow', '雪', '눈'],
    'kind.figure': ['她，提着灯', 'her, holding the lamp', '灯を持つ彼女', '등불을 든 그녀'],
    'noun.I': ['雪', 'snow', '雪', '눈'],
    'noun.i': ['雪', 'snow', '雪', '눈'],
    'noun.G': ['她', 'her', '彼女', '그녀'],
    'inkBled': ['雪铺开了一圈', 'the snow spread a ring', '雪がひとまわり広がった', '눈이 한 바퀴 번졌어요'],
    'inkPrinted': ['雪印到了对面', 'the snow printed across', '雪が向かいに写った', '눈이 건너편에 찍혔어요'],
    'reach.more': ['多了几格能走，还走不到她', 'more squares are within reach; she is not yet', '歩けるマスが増えた。彼女にはまだ届かない', '갈 수 있는 칸이 늘었지만 아직 그녀에게는 못 가요'],
    'guide.close': ['合上卡', 'Close the card', 'カードを閉じる', '카드를 덮어요'],
    'guide.open': ['把卡摊平', 'Open the card flat', 'カードを平らに開く', '카드를 펼쳐요'],
    'crushed': ['对面的石头合下来压住了你，回到起点', 'The stone facing you came down on you. Back to the start.', '向かいの石が下りてきた。はじめに戻る', '맞은편 돌이 내려와 눌렀어요. 처음으로 돌아가요'],
    'book.closed': ['卡已合上', 'card closed', 'カードを閉じた', '카드를 덮었어요'],
    'book.opened': ['卡已摊平', 'card open flat', 'カードを平らに開いた', '카드를 펼쳤어요'],
  },
};
