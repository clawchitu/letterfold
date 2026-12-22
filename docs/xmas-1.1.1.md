# 圣诞小篇《半棵树》进 App（1.1.1）

创意以设计稿为准，不改：蓝纸、白雪、一盏暖灯、两个纸人、一根红线；四关（合、雪、再下一场、半棵树）；结尾是一整棵白树跨在折痕上，走过的红线绕在树上成彩带，树顶是她的灯。规则全是第七章「墨晕」已有的，引擎不动。关卡数据、文案、配色以网页版 fold-proto 分支 `xmas-half-tree` 为准。

## 结构
- **关卡**：`Packages/FoldCore/Sources/FoldCore/Resources/xmas.json`，格式和 `levels.json` 一样，单独一个文件，`LevelPack.xmas()` 读。`levels.json` 不动，全书仍是 96 关。文案键一律 `xmas.*`，由 `tools/sync-xmas.sh` 从网页版生成，换关卡不改 Swift。
- **进度**：贺卡有自己的 `GameModel`（`.card` 模式），自己的存档键 `fold.xmas.*`，绝不读写 `fold.doneIDs`、跳过、折数、笺、章首这些正篇的键。
- **流程**：封面的蓝卡 → 贺卡封面 → 四关连着走 → 结尾。没有地图、设置、章首、笺、信、跳过。左上角的「书」回到打开它的地方。退出再进，接着上次没过的那关；四关都过了，进来先看结尾，可以重玩。
- **配色**：`Tok` 和 `PaperState` 加夜蓝的一套，只在贺卡里生效；正篇每个颜色的值和 1.1(34) 逐个相同。对比度照旧：走得动的格、石头、人物轮廓和文字对底色 ≥ 3:1（正文 ≥ 4.5:1）。「增强对比度」另有一套。
- **提示**：第一关有示范的手；任何一关一分钟没过，自动给一步提示（「？」的第一步）。
- **声音**：不加新声音。

## 什么时候出现（`SeasonalCard`，纯函数，有单元测试）
- 每年当地日期 12 月 1 日到 1 月 6 日（两头都算）：封面里夹一张蓝卡，谁都能打开，新玩家也行。
- 其他日子：封面不显示；过了第一关的人，章节地图每一卷的页尾留着一张蓝卡，随时能打开。没玩过的人看不到。
- 只看本机日历（公历）和时区，不联网，没有开关。DEBUG 下 `-today 2027-01-07` 可以改日期。

## 寄给一个人
- 结尾的按钮打开系统分享，默认分享结尾那张图（带这个玩家自己的彩带）。
- 链接是 `https://xmas.haoqianglyu.com/?by=名字`（网页版 share.js 读这个；`#` 后面的内容有的聊天软件会丢掉）。先可选地填自己的名字，再连同链接一起分享；不填就是不带名字的链接。App 自己不向任何服务器发东西；对方打开链接时，网址里的名字会随请求到网页的服务器，我们不存。

## 接口（两边同时写，按这个来）
- `Router.Screen.card`；`router.openCard()` 记下来处并进入，`router.closeCard()` 回去。
- `SeasonalCard.isInSeason(_ date: Date, calendar: Calendar) -> Bool`；`SeasonalCard.showsOnCover`、`SeasonalCard.showsOnMap`。
- `CardProgress.shared`：`solved: Set<String>`、`played: Bool`、`finished: Bool`、`ribbon: [Cell]`（最后一次过第四关走的路）。
- `CardShareImage.render(ribbon:) -> UIImage?`、`CardShareButton(ribbon:)`。
- `HalfTreeView(ribbon:progress:)`：跨折痕的整棵树加彩带，结尾画面和分享图共用。

## 不能坏的
前四卷：原有测试全过；同一批关卡在改动前后的截图逐像素相同。
