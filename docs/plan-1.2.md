# 折信 1.2 计划：卷五《回信》进原生（2026-12-22）

只读 + 短 `node` 实测写成；没跑 `swift test`、没开模拟器。基线：原生 `plan-1.2` = v1.1 `cf995ea`（1.1(34)，96 关）；原型 `fold-proto` 分支 `vol5` `315b904`。
标 **【定】** 的是我拍板的，后面跟理由；真要主人定的只在 §6。

**先纠正一个数**：卷五现在是 **24 关 / 全书 120 关**，不是 21 / 117。十七 5（turn17 ride17 shut17 over17 kept17）· 十八 5（ferry18 swap18 odd18 brake18 look18）· 十九 7（wax19 pass19 dark19 once19 roof19 far19 carry19）· 二十 7（near20 under20 before20 block20 last20 first20 send20）。"21" 是 11/4 `7b9b626` 时的口径，之后加了 block20 / last20 / first20 / carry19。**【定】24 关全移**：`check.js` 在 120 关上是绿的，砍关反而要动 id 和文案。

---

## 1. 现状

### 1.1 原生已有
- FoldCore：`Model / Rules / Game / Solver / Guide / Slips / Difficulty / SavedProgress`，规则到十六章（冰、滑、镜、融）。**没有任何 `her` / `reply` / 蜡**。`FoldGame`（`Game.swift`）是引擎，`Solver` 是 `check.js` 的移植。
- `levels.json`：96 关，字段 `id map tier needs expect len solution optional lamp trifold thaw`；**没有 `chapter`**。章节表写死在 `App/Sources/GameModel.swift`（`Chapter.all` 的 `levelIDs`、`Volume.all` 到卷四）。
- 存档按关卡 **id**（`fold.doneIDs` / `fold.skippedIDs` / 笺 / `bestFolds`），不按位置。
- 「？」逐步引导由 `levels.json` 的 `solution` 现算（`Guide.steps`），不手写；`App/UITests/PlaythroughPlan.swift` 由 `UIPlanTests` 从 `solution` 生成。
- 收信人的皮影（`Paper.swift` `Recipient`：发髻、提灯）已经有，现在画在 `G` 格上不动。
- 没有 CI。测试资源目录 `Tests/FoldCoreTests/Fixtures/` 已在 `Package.swift` 里 `.copy`。

### 1.2 「原生已有」对应原型哪条线
**`vol4`（`41af7ab`）**，不是 `main`。`main`（`220f999`）规则只到卷三，但多了 hint-skip 文案；`vol5` 同时包含 `main` 和 `vol4`（已核 `merge-base --is-ancestor`）。`vol5` 的前 96 关地图与原生 `levels.json` 逐关相同（实测 0 处不同）。所以 **`git diff vol4..vol5` 才是要移的量**：`logic.js` +91、`main.js` +105、`levels.js` +199、`i18n.js` +156、`check.js` +235、`gen.js` +103、`play.js` +61、`test.js` +108、`a11y.js` +4、`style.css` +10；`tools/slips.js` 无改动。

### 1.3 卷五加了什么
**规则（`logic.js`）**
| 章 | 规则 | 位置 |
|---|---|---|
| 十七 应 | 关卡旗 `reply`：`G` 只标她的开局格（是纸），`s.her` 是她现在在哪；`echo()`：你走成一步，她开着走 (−dc, dr)、合着走同一叠步（`land` 定面），前面不是地就等；`herCause()`；`isWin` 改成"合着同叠 / 开着同格"；撞墙她不动 | `logic.js:131–134, 573–602` |
| 十八 渡 | 无新 tile：影子、鹤（`carried`）、化冰对她跑同一段；`roll()` 的 `held` 也看她（她是刹车） | `logic.js:484` |
| 十九 封 | tile `s`（蜡，是纸）/ `w`（封住，运行时）；`seal()` 在 `stamp` 管线最后；`sealedAt`：不压、不投影、不洇、不滚、鹤不落；开着可从封住对跨折痕；`together()` 同拍进对被拒（`stepBlock` 原因 `together`）；`echo` 跨折痕按 ±1；`isWin` 的蜡规则（你在 `w`、她在对面格） | `logic.js:70–77, 192–209, 216, 252, 389–393, 594–598` |
| 二十 寄 | 无新 tile：三折 + `reply`；`flapIn/flapOut/flapBlock` 对她各算一次，第三页折不到她身上（拒绝，不是死）；摊着合书她在第三页 = `herOff` | `check.js:74–96`、`main.js:402–406, 661–672` |

**关卡字段**：`reply: true`、`waits`（她等的次数下限）、`chapter` 17–20；`expect` 多了 `needsReply needsWait waits needsHerRide needsHerFly needsSwap needsSeal needsPass`。
**tile 字母**：只加 `s`、`w`。**没有新输入**。
**笺**：四张——`slip.reply / ferry / seal / send`（各 `title / body / pic` ×4 语）；`tools/slips.js` 里**没有**它们的演示脚本，要在原生 `Slips.swift` 里写。
**文案**：`strings` 新增 58 键 ×4 语（`vol.5`、`chHead.17–20`、`ch.N.line`、`paper.chN`、`letter.17–20.{title,body,sign,end}`、`her*` 九条、`sealed`、`no.together`、`no.flapHer`、`kind/noun.s/w`、四张笺）；`levelTexts` 新增 24 关 ×4 语（名 / 一句 / 提示 / hint1）。原型里 `herRode / herFlew / herBrake / herSwapped` 有字没接线。

### 1.4 分歧清单
"意图"列是按设计文档判的胜方。D1–D6 两边都要改并各配测试；D7 是文档错。

| # | 分歧 | 文件:行 | 意图 → 改谁 |
|---|---|---|---|
| D1 | **合着点格寻路不一样**：原型 BFS 的已访问按"叠"记；原生按真实格记、只有终点按叠比（10/20 试玩修的，`0dac94a` 又加了 `exact`）。卷一到四只影响可达性；卷五里**路径就是她的应答**，同一次点格两边她停在不同格 | `logic.js:309–331` ↔ `Rules.swift:247–272` | 原生对（单步能走的，点格也该能走）→ 改原型，两边共用一组路径向量 |
| D2 | **15-2 压碎冰后掉不掉**：`main.js` 已在 `b053640` 对齐原生（合着 ≥155° 不重读，开到 <155° 才掉）。还没对齐的：`play.js` 合着每 5° 都判（180→175 就摔）；两边求解器的 `sweep` 也是一离开 180 就判死（15° 步的 180→165） | `main.js:345–348` = `Game.swift:178`；`play.js:121–131`；`check.js:37–66`；`Solver.swift:212–243` | `b053640` 注释 + `Game.swift:171–177`：合着手抖不动任何东西 → 改 `play.js` 和两个求解器 |
| D3 | **求解器合着→合着会重压**：只要终角 ≥155 就 `press`，180→165→180 白压两次（实测湿墨板 g 1→2→3）；引擎只在姿态变成合上时压。后果：15° 步下 `print`(7-2) 成本 3→2、`over`(10-6) 5→4 是假的；去掉 165 后 120 关仍全可解（实测），所以修了不会有关变无解 | `check.js:63` ↔ `main.js:414, 453`；`Solver.swift:234` ↔ `Game.swift:207–212` | `check.js:194 pressed()`：压 = 书合上那一下 → 两个求解器都改 |
| D4 | **她在第三页、摊着合书**：`check.js` / `play.js` / `herCause` 判 `herOff`（重来）；`main.js` 只对你查 `offBook`，她活着留在书外，之后合着走她全程"等"——白改距离。二十章 7 关里 6 关（你在左页、她在第三页）在网页版上可以这样抄近路；first20 不受影响（你也在第三页，会先摔） | `main.js:343–344` ↔ `check.js:52–53`、`play.js:134`、`logic.js:589`、design-ch20 §1 | 设计稿：重来 → 改 `main.js` |
| D5 | **乘影到位算不算赢**：原生 `slid` 后 `checkWin`，求解器出队即判；`main.js` 只在走步 / 换姿态 / 换折痕后判（`:267 :477 :583 :678`）。卷五里影子把她送到你格上就是相遇 | `Game.swift:186` ↔ `main.js:336–365` | 求解器 → 改 `main.js`；原生把她的滑 / 鹤载也接上 |
| D6 | **`needsPass` 两个裁决**：`check.report()` 给 false，`gen.full()` 给 true（pass19 / far19 / first20）；门禁读 gen 的（`check.js:655`），但 `export.js:20` 导出的是 report 的 → `levels.json` 里这三关声明了 `needsPass` 而 `expect.needsPass=false`，原生 `testEachLevelNeedsWhatItDeclares` 会红 | `check.js:565, 655` ↔ `export.js:20` | `check.js:655` → 导出 gen 的裁决；Swift 用 `shortest()` 口径（并列时比步数） |
| D7 | design-hard-pass §8.3「solver 合书不压死她、引擎压」 | — | **不存在**。今天重放：板②求解器的 par 2 路是另一条（她经 (7,2) 的影子到 (1,2)），`play.js` 逐步走 = SOLVED；文档里那条"60° 下、下、合"两边都判压死（`test.js:565–569`）。design-ch19 §3 也已写"未复现"。结案，由 §3 的机制覆盖 |
| D8 | **文案 ≠ 引擎**：`slip.send.body` 写"折着她朝你走，每步近两格；等只在折着时值一格"，design-ch20 §1 实测是"折着走路叠距不变；摊着走一步折上来差两叠；等在两种折态都值一"（`glance.js` 已改，笺没改） | `i18n.js` `slip.send.body` ×4 | 实测 → 改笺 ×4。`letter.20.body` 同一句是信的口吻，见 §6 |
| D9 | `FoldGame.walk(to:)` 遇到被拒的一步不停，继续试后面的格；`main.js:571` 第一步不通就停。十九章 `together()` 会在路中间拒 | `Game.swift:396–398` | 原型 → 改原生 |
| D10 | 仅原生有的规则级行为：`lockWindows` 只看**你**够不够得着影子，决定松手后页停在哪。十八章灯 L 的影子在她那页，你够不着 → 不吸附，玩家要徒手停准 30° / 50° / 60° | `Rules.swift:568–600` | 【定】锁窗按"你或她任一人够得着"算。理由：ferry18 / look18 / carry19 的解全靠停准窗口，卷三起原生一直替玩家吸附 |
| D11 | 她长什么样：design-vol5 §3 = 发髻、提灯；design-ch17 §2 = 淡墨圆 + 小白信（原型占位 sprite） | — | 【定】用 vol5 §3，即现成的 `Recipient`。理由：卷一终章起她就是这个皮影 |

另记：全 120 关用 5° 全角度（不含合着→合着）重解，成本与默认角度集一致——**没有只在原生自由角度下才有的近路**（实测）。

---

## 2. 步骤（每步一个 PR）

约定：≤600 行不含生成物（`levels.json`、`*.xcstrings`、`traces/*.jsonl`、`PlaythroughPlan.swift`、`project.pbxproj`）。CI 绿 → Opus + Fable 各一审 → 最多 3 轮。**规则（A–C）全部先于美术（D–E）**。模拟器只在 D 以后用，一次一台。
"一口气" = 约 40 次工具调用的 agent 能整个拿下；"要拆" = 按括号里的切法分两次交。

### A. 地基（原型 3 个 PR，原生 2 个）
| PR | 目标 | 文件 | 行 | 依赖 | 验收 | agent |
|---|---|---|---|---|---|---|
| **A1** 原型 | 无头引擎 `tools/engine.js`（从 `play.js` 抽出状态机，子步规则同原生：每步 ≤5°、最后一步不足 5° 也走），`play.js` 改用它；`tools/trace.js` 导出 §3 的夹具；`test.js` 加"求解器每条边在引擎里重放"的差分（把 ch19 §3 说的 27 万次转移差分收进仓库） | `tools/engine.js` `trace.js` `play.js` `test.js` | ~500 | — | `node tools/test.js` 绿；`node tools/trace.js --self` 120 关最短解在 engine 里全赢；`play.js` 对 24 关设计稿里的命令行输出不变 | **要拆**（先 engine + play，再 trace + 差分） |
| **A2** 原型 | 修 D1 D2 D3 D4 D5 D6 D8 的原型侧，各带 `test.js` 用例 | `logic.js` `main.js` `check.js` `gen.js` `export.js` `i18n.js` `test.js` | ~250 | A1 | `node tools/check.js` 绿 120；新用例名：`findPath shut = single steps`、`shut wobble holds`、`no re-press shut to shut`、`herOff on a flat close`、`win after a ride`、`export ships gen needsPass` | 一口气 |
| **A3** 原型 | `main.js` 的转角 / 走步 / 摔 / 判赢改成调 `engine.js`，网页版和夹具是同一个引擎；重新部署 vol5.haoqianglyu.com | `main.js` `index.html` | ~200 | A2 | 浏览器里 24 关按 `hint` 文案走通（agent 用无头浏览器跑，不是模拟器）；D4 的摊着合书在网页上是"重来" | 一口气 |
| **A4** 原生 | **数据驱动**，不加关：`level-extras.js` 补 `chapter / reply / waits`，`solution` 在 reply 关写成 7 元 `[c,r,a,压过,face,hc,hr]`；`sync-from-proto.sh` 加 `LF_MAX_CHAPTER`（只同步到第 N 章）并写 `tools/proto.lock`（原型 SHA）；`Level.chapter`；`Difficulty.parMax` 按 `chapter` 不按 id 集合；测试里写死的 96 / 下标区间 / 逐关 len 数组换成从数据推 + `Fixtures/ids-1.1.txt`（已上架的 96 个 id 只增不减）；`Chapter.numeral` 表补到二十 | `tools/*`、`Model.swift` `Difficulty.swift`、`FoldCoreTests.swift` `ParTests.swift`、`GameModel.swift` | ~350 | — | `LF_MAX_CHAPTER=16 tools/sync-from-proto.sh` 后 `levels.json` 的 diff 只有新增的 `chapter` 键；`swift test` 绿；测试源码里 grep 不到 `96` 和 `91..<96` | 一口气 |
| **A5** 原生 | §3 的重放测试接上，先只跑旧 96 关（`traces/vol1–4.jsonl`）；修原生侧 D2 D3 D9 和重放抓出来的任何旧分歧 | `Tests/…/TraceReplayTests.swift`、`TraceDriver.swift`、`Solver.swift` `Game.swift`、夹具 | ~400 | A1 A2 A4 | `swift test --filter TraceReplayTests` 绿（96 关 × 最短解 + 15° 解 + 随机走）；`tools/check-generated.sh` 无 diff | **要拆**（驱动 + 比较器；再修分歧） |

### B. 规则：FoldCore，一章一章进（每章：引擎 → 求解器 + 同步）
| PR | 目标 | 文件 | 行 | 依赖 | 验收 |
|---|---|---|---|---|---|
| **B1** 十七·引擎 | `Board.her / reply`（【定】她放在 `Board` 里，像 `logic.js` 的 `s.her`：`Rules` 的签名不动，40 多处调用不改）；`Rules.echo`、`isWin`；`FoldGame`：走步后应答、合页对她乘影 / 压 / 鹤 / 化、任一人死两人回开局、撤销带她；事件 `.herStepped .herWaited .herSlid .herCarried .herFell(cause)` | `Model.swift` `Rules.swift` `Game.swift`、`Chapter17Tests.swift`、`traces/vol5.jsonl`（只含十七章） | ~450 | A5 | 夹具自带关卡定义，所以**不需要先同步 `levels.json`**；`TraceReplayTests/testVol5` 十七章 5 关全绿；`Chapter17Tests`：`testEchoMirrorsOpenAndStacksShut` `testSheWaitsAtEdgeCreaseGapStoneDoor` `testBumpDoesNotMoveHer` `testEitherDeathSendsBothHome` `testUndoRestoresHer` |
| **B2** 十七·求解器 + 同步 | `FoldState` 加 `hc hr`；`sweep / flipOf` 带她；`Expectation` 加八个新旗；`needsReply / needsWait / waits`；`LF_MAX_CHAPTER=17` 同步（101 关）+ 全部卷五文案（生成物，一次进完）；`testProtoSolutionsReplayInTheGame` 比她的格 | `Solver.swift` `Model.swift`、测试、生成物 | ~350 | B1 | `swift test` 绿；`testMatchesJavaScriptSolver` 含 5 新关；`Solver.shortest` 的路径与 `solution` 逐状态相同 |
| **B3** 十八 | `roll` 的刹车看她；`rest()` 化她脚下；D10 锁窗；模型 `noHerRide / noHerFly / swap` → `needsHerRide / needsHerFly / needsSwap`；同步到 18（106 关） | `Rules.swift` `Game.swift` `Solver.swift`、`Chapter18Tests.swift` | ~300 | B2 | `testSheIsABrake` `testRestMeltsUnderHer` `testLockWindowForHerShadow`（ferry18 在物理 30° / 50° 各有一个窗）；重放 5 关绿 |
| **B4** 十九·引擎 | `Tile.wax "s"` / `.sealed "w"`；`seal()` 在管线最后，`Stamp.Kind.seal`；`sealedAt` 的五处例外；跨折痕邻格；`together()` + `Block.together`；`echo` 跨折痕；`isWin` 蜡规则；`FoldGame.step(dc:dr:)`（封住半格朝折痕一步 = 跨过去，`main.js:554`）；`Describe.swift` 读屏词 | `Model.swift` `Rules.swift` `Game.swift` `Describe.swift`、`Chapter19Tests.swift` | ~450 | B3 | `testSealIsLastInThePress`（once19：两块胶先粘、再封）`testSealedStackNeverPresses` `testSealedStoneCastsNoShadow` `testTogetherRefusedNotFatal` `testWinIsYouOnWaxSheOnMate`；重放 7 关绿（含 carry19） |
| **B5** 十九·求解器 + 同步 | 模型"蜡当纸" / `meet`；`needsSeal`；`needsPass` 用 `shortest()` 口径（D6）；同步到 19（113 关） | `Solver.swift`、测试、生成物 | ~250 | B4 A2 | `testEachLevelNeedsWhatItDeclares` 对 pass19 / far19 / first20 的 `needsPass` 为真 |
| **B6** 二十 | 三折带她：`switchCrease` 重读她、`FlapBlock.her` + `.flapRefused(.her)`、`creaseBlock`、活页压下时重读她、`offBook` 对她（`.herFell(.off)`）、三折死后摊平重来；`Solver.flapOf` 带她；同步到 20（**120 关**）；`testTheCurve` 的两个例外写成数据：十八章以 easy 开章（design-ch18 §3.1）、二十章以尾声 send20(easy) 收尾（design-ch20） | `Game.swift` `Rules.swift` `Solver.swift`、`Chapter20Tests.swift`、生成物 | ~350 | B5 | `testFlapWillNotFoldOntoHer`（under20）`testFlatCloseThrowsHerOff`（send20）`testFirst20SameBeatRefused`；重放 24 关全绿；`swift test` 全绿，耗时记进 PR |

### C. 规则收尾
| PR | 目标 | 行 | 依赖 | 验收 |
|---|---|---|---|---|
| **C1** 引导 / 死局 / UI 计划 | 【定】reply 关的「？」不认路线，**每次从当前局面现解**（`Solver` 从活板 + 她的格出发，后台线程），无解就指向撤销。理由：多走一步她就不在路线上了，按路线匹配几乎总是"离线"；现解对换板也免维护。`checkDeadEnd` 对 reply 关开启（蜡一封不可逆，carry19 的"先封"是无声死局）。`UIPlanTests`：reply 关一格一 tap（design-ch17 §3：走的顺序决定她停哪），任一人在影子上就用 `creep` 不用 `lean`（过冲会摔她） | ~350 | B6 | `GuideTests`：24 关从开局逐步照引导走全赢；每关随机走 10 步后再照引导走仍赢或报死局；`LF_WRITE_PLAN=1 swift test --filter UIPlanTests` 生成 24 关计划，重跑无 diff |

### D. App 层（先能玩，占位图形）
| PR | 目标 | 文件 | 行 | 验收 | agent |
|---|---|---|---|---|---|
| **D1** | `GameModel` 镜像她：位置、撤销、事件 → 字幕 / 读屏 / 触感 / 声音的最小接线；赢的流程（§4.0）；`Volume(id:5, firstChapter:17)` **无 `release`**；十七–二十章由 `levels.json` 的 `chapter` 生成（【定】只对 ≥17 章这样做，1–16 的表不动，加一条测试核对它和 JSON 一致） | `GameModel.swift` `LevelScreen.swift` `L10n.swift`、`make-strings.js` NATIVE（`vol.5` 卷名 回信 / Reply / 返信 / 답장、`ch.17–20`、`map.book5`、`map.toBook5`…） | ~450 | 编译过；`-startLevel 97` 能进 turn17；`MapUITests` 新例：十六章全通的存档下卷五页可翻、十七章卡片是开的、没有日期字样 | **要拆**（模型 + 事件；卷 / 章 / 地图） |
| **D2** | 画她：三套渲染都要有——竖屏相机书（`CameraBook`）、横屏 / Duo 的侧翻（`legacyBody`）、合着的描图纸（`BackFace`）；reply 关 `G` 格不再画静止的 `Recipient`；占位的蜡（红圆） | `BookView.swift` `Paper.swift` | ~450 | 截图：turn17 开 / 合、ferry18 斜 50°、wax19 封前封后、near20 三态；Duo 一张 | **要拆**（竖屏；Duo + 合着） |
| **D3** | `PlaythroughUITests` 用生成的计划通 24 关（本地、一台模拟器，分四章四次跑） | `App/UITests/*` | ~150 | 四次各自绿；每关 `PlanLevelUITests` 的截图存档 | 一口气（跑得久，调用少） |

### E. 美术与完成度（一章一个 PR，内容见 §4）
**E1** 十七（~500，要拆：皮影 + 纸；笺 + 章首 + UI 测试）· **E2** 十八（~350，一口气）· **E3** 十九（~500，要拆：蜡 / 桥 / 封的那一拍；笺 + 章首 + UI 测试）· **E4** 二十（~450，要拆：第三页上的她 + 拒折；信 + 章首 + 收卷）。
每个验收：`ChapterNNUITests`（每关真拖页通关 + 章首静帧 + 笺）、普通 / 高对比 / 减少动态 / 超大格子各一张、四语各一张关卡名与章首、`ChapterNNGuideUITests`（照「？」走赢）。二十章另加：终信 `letter.20`、读完回地图卷五页落章印。
**E5** 无障碍与声音（~350，一口气）：读屏转子「她」、棋盘 value 报她的位置（不报距离）、声音模式里她的方位音、她的脚步（比你低半度、晚一拍）、等 = 无声、封 = 卷一落印那一声 + `落印` 触感、同拍被拒 = 两人各抖一下 + `撞墙` 触感；切换控制走通 wax19。
**E6** 发版准备（~150）：版本 1.2 (35)、README 一节、商店文案四语（120 关、What's New）、全 120 关本地通关一遍。**不上传 TestFlight、不提交**，等主人的话。

### 执行时的调整（2026-12-22，把关人定，覆盖下面那一行）
第六卷要赶 2027-02-06 春节，1.2 越早能提交越好；第十七章也要先能玩。所以规则不等四章全搬完才动 App 层，分三条线，每条线内部串行：
- **原型线**：A1 → A2 → A3，仓库是 fold-proto，PR 的底是 `vol5`。
- **规则线**：A4 → A5 → B1 → B2 → B3 → B4 → B5 → B6 → C1。
- **App 线**：**B2** 合并后（那时才有第十七章的关卡和文案）开 D1 → D2a（只画她：竖屏、折叠屏、合着的纸）→ C1a → E1，此时第十七章能玩；之后 E2、E3、E4 各等对应规则（B3 / B5 / B6）合并，再 D3 → C1b → E5 → E6。
- C1 拆成两半：**C1a**「？」从当前局面现解（B2 之后就能做，E1 的「照提示走赢」测试靠它）；**C1b** 死局提示和 24 关的 UI 计划（等 B6）。
- D2 的截图按章补：蜡和桥的占位进 E3 前的第一步，第三页上的她进 E4 前的第一步。
- A4 的第一件事：把 `ch.15` / `ch.16` 的名字补进 `make-strings.js`（现在一同步就会被删掉，§5 说的「幂等」不成立）。
- 原生同一时间最多两个 PR 在写（规则线一个、App 线一个），各在自己的 worktree；改到同一个文件的先后合。
- §6 的第 2 条：信留作诗，不改；笺按实测改。第 3 条：照搬，不补关，记进完成报告。

原计划的顺序：**A1 → A2 → A3 → A4 → A5 → B1 → B2 → B3 → B4 → B5 → B6 → C1 → D1 → D2 → D3 → E1 → E2 → E3 → E4 → E5 → E6**（A1–A3 在原型仓库，可与 A4 并行；A5 起严格串行）。

---

## 3. 原型 ↔ 原生 等价检查

三层，全部机械，CI 只用提交进仓库的夹具，不需要原型在场：

| 层 | 证明什么 | 怎么做 |
|---|---|---|
| L1 引擎 ≡ 引擎 | 同一串输入，两边每一步之后的状态和事件相同 | 原型 `trace.js` 用 `engine.js` 导出；Swift `TraceReplayTests` 用 `FoldGame` 重放，逐步比 |
| L2 求解器 ≡ 求解器 | 成本、`len`、各 `needs*`、最短路逐状态相同 | 现有 `testMatchesJavaScriptSolver` + `solution`（加她的格）与 `Solver.shortest` 逐状态相等 |
| L3 求解器 ≡ 引擎（两边各自） | 求解器认为能走的每条边，引擎走出来是同一个状态 | 原型：A1 的差分（全部边）；原生：`SolverEngineParityTests`，每关取求解器探索到的至多 5000 条边在 `FoldGame` 里重放 |

`main.js` 带 DOM，进不了这个证明——所以有 A3（让网页版调 `engine.js`）。A3 之前网页版只算"参考"，D4 / D5 就是这么漏的。

### 3.1 夹具
路径 `Packages/FoldCore/Tests/FoldCoreTests/Fixtures/traces/vol{1..5}.jsonl`，一行一个 JSON，确定性生成（PRNG mulberry32，种子 = FNV-1a32(关卡 id) + 轨迹序号）。总量目标 ≤ 2 MB。

```
{"v":1,"proto":"<sha>","sub":5}                                  ← 文件头
{"t":"carry19#best","level":{"id":"carry19","map":[…],"lamp":"L","reply":true},"s":S,"g":[…]}   ← 一条轨迹的开头：关卡自带，不依赖 levels.json
{"x":["a",120],"o":"ok","e":["herWait"],"s":S}                    ← 一个动作、结果、事件、动作后的状态
{"x":["s",0,1],"o":"no:together","e":[],"s":S}
{"x":["a",180],"o":"dead:herStone","e":[…],"s":S,"g":[…]}        ← 格子变了就附整张 g
```

**动作 `x`**（就是玩家能做的全部）：`["a",角]` 转到该角并**停下**（转 + `rest`）· `["m",角]` 只转不停（拖动中途：合着手抖、"动着不化冰"）· `["s",dc,dr]` 单步（含会被拒的）· `["w",c,r]` 点格走（寻路，逐格走，被拒或赢了就停）· `["f"]` 翻 · `["c"]` 换折痕 · `["u"]` 撤销 · `["r"]` 重来。角是折角（0 摊平…180 合上），可以不是 5 的倍数。

**结果 `o`**：`ok` · `win` · `no:<edge|stone|card|door|gap|crease|together|flap:stone|flap:cover|flap:her|flip:…>` · `dead:<fell|stone|glue|off|melt|herFell|herStone|herGlue|herOff|herMelt>`。

**状态 `s`** = `[c, r, hc, hr, a, face, gh, sh, nb, flags]`
- `c r`：你，当前视图的**可见列**（同 `logic.js` 的 `state.char`）；`hc hr`：她，非 reply 关为 −1
- `a`：视图里那道折痕的折角；`face`：0–3
- `gh`：整张地图（**地图列**，含第三页，与 face 无关）各行用 `/` 连起来的 FNV-1a32；变了那行同时带 `g`（完整各行），失败时能直接打印差在哪格
- `sh`：此刻影子表 `"c,r>源列"` 排序后的 FNV-1a32（抓封住的石头不投影、镜子、灯位）
- `nb`：你此刻合法的单步落点，排序后的 `"c,r;c,r"`（抓同拍被拒、跨折痕、合着落哪一面）
- `flags`：1 已赢 · 2 压过至少一次 · 4 书是合着的

**事件 `e`**（有序）：`roll:c,r>c,r[:f|:s2|:w|:i]` `bleed:n` `crack:…` `door:…` `ink:…` `glue:…` `crane:…` `freeze:n` `seal:c,r|c,r` `melt:…` `froze:n` `slide:c,r` `carry:c,r` `her:c,r` `herWait` `herSlide:c,r` `herCarry:c,r`。压的管线顺序必须逐项相同（十九章"封在最后"靠它守）。

**每关的轨迹**：`best`（`gen.bestPath`，单步展开）· `s15`（15° 步的解，等于按钮控制那条路，D3 靠它守）· `rnd`（随机走：卷五每关 8 条 × 80 动作，旧关 3 条 × 60；单步 45%、转并停 30%、点格 8%、只转 5%、翻 / 换折痕 5%、撤销 5%、重来 2%；其中一成的角不是 5 的倍数；死了继续走，赢了结束）· `neg`（只卷五：设计稿"显眼的路为什么死"逐条写成用例表 `tools/trace-cases.js`，带期望结果——first20 同拍进蜡被拒、carry19 先封之后她永远出不了口袋、ferry18 从 30° 直接合她掉下去、send20 摊着合书 `herOff`、under20 折被拒、roof19 第一合她在蜡上被压、wax19 不合先走过不去）。

**失败时打印**：关卡 id、轨迹名、第几个动作、期望 / 实际的 `o`、`s` 逐字段、两张格子图。分歧处理固定三步：查设计稿定意图 → 改错的一边并加单元测试 → 重新生成夹具。

**新鲜度**（CI 另一个 job）：按 `tools/proto.lock` 的 SHA 检出 fold-proto，重跑 `sync-from-proto.sh`、`trace.js`、`LF_WRITE_PLAN=1 swift test --filter UIPlanTests`，`git diff --exit-code`。

---

## 4. 美术

### 4.0 全卷共用（D1 / D2 / E1 落地）
| 要画的 | 延伸哪段代码 | 设计稿没说死、我定的 |
|---|---|---|
| 她：走（2 帧）、等、灭灯、相遇 | `Paper.swift` `Recipient / RecipientShape / RecipientPole`，加 `frame` `pose` `lampLit`，走路帧节奏同 `Puppet`（240 ms） | 【定】起步晚 **80 ms**（稿子说"一帧"，16 ms 看不出）。等：灯笼下垂约 8°、身子转向挡她的那一侧，400 ms 回正，无声。死：灯灭 + 现有的摔 / 压扁动画，两人同时回开局。减少动态：无延迟，200 ms 淡入淡出，等只换一帧静姿 |
| 她不留线 | `ThreadView` 不动 | 【定】朱线只画你的，她没有线。理由：稿子"永远不画连线、不显示距离"；你的线是全书的识别物，留着 |
| 相遇（过关） | `GameModel` 的「啊哈」时间轴 | 【定】reply 关过关**不自动合书、不自动摊平、不落「通」**：两人并肩，灯亮 300 ms，「信，送到了。」淡入。理由：相遇可能发生在影子上（look18）或开着的封住对两侧（first20），书一动画面就不成立；也守住"全卷只有一次朱红" |
| 回信笺 | `Theme.swift` `PaperState` 加 `.reply`（透光 0.2）；`Chapter13Marks` 的 `IceGrain` 那种程序纹理的做法 | 【定】淡竖行字迹**固定画在右页**，三折关的第三页画信的背面（横向折痕 + 透过来的反字）；不跟着她的开局页走。理由：纸是这一卷的材质，不该变成"她在哪一页"的提示。高对比不画 |
| 读屏 | `GameModel` 播报段、`BookView` 转子 | 【定】她每次**等**都播（短句）——这是盲玩家知道距离变了的唯一办法；屏幕字幕每关只出前两次，之后只靠姿态。棋盘 value 报"她在第 c 列第 r 行、哪一页"，不报距离。原型没接线的 `herRode / herFlew / herBrake / herSwapped` 在原生接上 |

### 4.1 十七 应（E1）
- 章印 **等**；章首小书 `ReplyBook`（照 `IceBook` 的 150×150 做法）：稿子定的"你走一步，对岸的灯动了一下"。
- 笺 `reply`：`Slips.swift` 写演示（17-1 的两拍：你往左一步她等、合上同叠）、`SlipIcon` 字形（两个小人、一条对称轴）、`MiniBook` 格子。触发 = `level.reply`。
- 关卡里新画面只有她本人；17-4 的钥匙 / 门、17-5 的胶是旧件。

### 4.2 十八 渡（E2）
- 章印 **随**；章首 `FerryBook`：【定】页斜着、灯在左岸、她站在影子上被送过一格（稿子没写十八章的空镜）。
- 她乘影：影子格上她的脚下加现有的 `ShadeMark` 强调；乘影触感沿用（跟影子速度的连续触感），`cbececd` 的规则"弯折 / 活页门的影子不算"照旧。
- 鹤载她：`Chapter10Marks` 的飞行动画，乘客换成她；她是刹车：松石停在她跟前时她的灯晃一下（`Chapter9Marks` 的停住动画）。
- 笺 `ferry`：演示 18-1（斜到 30° 她踏上影子、到 50° 被送一格）。触发 = `reply` 且灯含 `L`（首见 ferry18）。

### 4.3 十九 封（E3）
- 章印 **缄**；章首 `SealBook`：【定】一滴蜡、页落下、朱红一闪、再打开蜡两侧各一道短桥。
- 蜡 `s`：【定】圆滴（格宽 0.44）、印章红、中间一枚纸色小方印痕——和胶（`GlueDrop` 泪滴形、琥珀色）在形状和颜色上都分开。高对比：黑圈 + 内方框。
- 封住 `w` + 对面格：【定】两格各画一道从格心到**朝折痕那条边**的短横条，两页折痕边上同一行各点一个小朱点。理由：封住对不一定贴着折痕（once19 的蜡在 (1,1)，对面是 (6,1)），原型也只是各画半截；折痕上的点让远的一对也读得出"这一行是通的"。高对比：3 pt 黑条 + 白衬。合着的描图纸上：这一叠画实心蜡 + 实线圈。
- 封的那一拍：两格同时朱红压印，180 + 90 ms 回弹（`Seal` 的时序），触感 `落印`，声音用卷一印章声。减少动态：200 ms 淡入。
- 同拍被拒：两人各往里探半格再弹回（现有"走不到的格子轻抖"），字幕 `no.together`。
- 封住的石头不投影：【定】影子 200 ms 淡出而不是瞬间消失，石头上压一个小蜡点。理由：dark19 / carry19 的死局就是"影子没了"，得让人看见它是怎么没的。
- 笺 `seal`：演示 19-1（合上封住、开着跨过去）。触发 = 地图含 `s`。

### 4.4 二十 寄（E4）
- 章印 **答**；章首 `SendBook`：稿子定的"两个人、一滴蜡，书合上，再打开那一叠还封着"，在 `TrifoldBook` 上改。
- 第三页上的她：`Chapter12Marks` 三种视图（摊着 / 活页视图 / 折上来的两层叶）都要能放她；折上来后她在叶的顶层。
- 折被拒（会折到她身上）：第三页停在 `foldMin − 5` 再弹回（现有 `flapRefused` 动画），她的灯晃一下，字幕 `no.flapHer`。
- 摊着合书她被甩出去：沿用十二章你的 `offBook` 动画，换成她。
- 终信 `letter.20`（署「——两岸」）+ `letter.20.end`；地图卷五页落章印。
- 笺 `send`：演示 20-1。触发 = `reply` 且三折。文案按 D8 改过的。

---

## 5. 风险、坑、迁移

**换板不改代码（look18 / carry19 / first20）**
现在**还不行**，缺四样，A4 + C1 补齐后就行：
1. `levels.json` 没有 `chapter`，章归属和 `PAR_MAX_CH` 靠 Swift 里的 id 集合（`Difficulty.swift:35–38`、`GameModel.swift` `Chapter.all`）→ A4 导出 `chapter`。
2. 测试写死了逐关 `len` 数组和下标区间（`FoldCoreTests.swift:11, 126–143`）、id 列表（`ParTests.swift`）→ A4 改成从数据推。
3. 引导按路线匹配，换板后路线变 → C1 现解，天然跟板走。
4. `ChapterNNUITests` 里手挑的坐标和静帧 → 【定】这三关**只走生成的计划**（`PlanLevelUITests`），不写手挑坐标的测试，不进章首 / 笺的演示。
补齐后的换板流程（零 Swift 改动）：原型改 `levels.js` 的 `map` + `i18n.js` 该关 4 语的提示 → `check.js` 绿 → 更新 `proto.lock` → `sync-from-proto.sh` → `trace.js` → `LF_WRITE_PLAN=1 swift test --filter UIPlanTests` → 提交生成物。**前提是 id 不变**；换概念也沿用原 id。

**存档迁移**
- 按 id 存，1.1 的 96 个 id 不动（A4 的 `ids-1.1.txt` 守着）；24 个新 id 与旧的无重名（实测；旧关里已有 `ferry` `brake` `look` `turn` `ride` `over`，新关都带章号后缀）。`lamp@8 → leftLamp` 的改名表照旧。
- 1.1 通关的人：十六章全通 → 十七章按严格规则直接开，无日期锁（`Volume` 5 不设 `release`）。跳过的关（`skipped`）不算送达，规则不变。
- 新的四张笺对旧存档是"未见"，首次进对应关时出；`SlipID` 20 → 24（`SlipsTests.swift:95` 的 "n / 20"）。
- 若关内进度有落盘（实现者先查 `GameModel` 的恢复逻辑），快照要带她并加版本号，旧快照读成"无她、回开局"。

**会直接崩或露原始键的写死处**
- `GameModel.swift:46–47` 数字表只到"十六"→ 十七章在中 / 日文下**数组越界**。`:64` 章印表 `min(15, id − 1)` → 十七到二十全显示「春」。
- `LevelScreen.swift:150–151` 章首键表、`:522–560` `book4` 分支和小书的 `chapter.id ==` 链；`GameModel.swift:590`、`Screens.swift:883` 的 `volume == 4` 纸色；`Screens.swift:754, 1015` 的卷页。
- `ch.17–20` / `vol.5` 的名字原生自己有一份（`make-strings.js` NATIVE；原型的 `vol.5` 是"卷五"这个序号，原生的 `vol.N` 是卷名）——1.1 出过地图卡片显示 `ch.15` 的事（`82e9a0f`）。
- `make-strings.js` 会读旧的 `Levels.xcstrings`（保 `lamp` / `back` / `leftLamp` 三关的字），所以它有状态但幂等；CI 的新鲜度检查要在已提交的目录上原地跑。

**玩法 / 手感**
- 点格走远路时她的应答取决于寻路选的路：D1 修完两边一致，但玩家未必预料得到。【定】reply 关点远格照常走（不禁用），引导一律一格一格给。
- 自由角度：原生子步从当前角起每 5° 一步，锁窗中点常不是 5 的倍数；夹具含非 5 倍数的角来守这一块。
- `FoldDriver.lean` 假设"人在纸上"；她在影子上时过冲会摔她 → 计划生成器改用 `creep`（C1）。
- reply 关状态多一维：`Solver` 现解引导放后台线程，`checkDeadEnd` 同；B6 记录全量 `swift test` 耗时，超过现状两倍就给 reply 关的随机走减量。
- 【定】`Difficulty` 的 v2 指标**不为 reply 关移植**（`testMatchesJavaScriptMetric` 跳过 `reply`，`expect.difficulty` 当数据用）。理由：它是原型的设计门禁，移植要带她重探全图、慢、对玩家没有产出；等价性由 §3 守。
- 【定】`letter.16.end` **不改**成「卷四《冰》完。／卷五，回信。」。理由：1.1 已上架，稿子自己写了"不改也不欠债"。

**无障碍 / 布局**
- 减少动态：她的延迟、灯的明灭、封的回弹、被拒的探身都要有 200 ms 线性替代；等的静姿不能只靠动画表达（读屏句 + 姿态）。
- 高对比：她 = 黑身白描边、灯只描边（`Recipient` 已有）；蜡 / 桥 / 折痕点见 §4.3；回信笺的字迹不画；她和你同格（同页相遇前一瞬、合着同叠）时两人各偏 1/4 格，不叠成一个黑块。
- Duo / 横屏走另一套渲染（`legacyBody`，竖折痕）+ 合着的 `BackFace`：她、蜡、桥在三套里都要有（D2 分两半就是为这个）。三折 + 两人在 Duo 内屏 951×669 上最挤：`DuoUITests` / `LayoutStabilityUITests` 各加一关 last20。
- 超大格子（92 pt）下她可能在滚出屏的那半页：沿用"下页还有 n 行"，她动了而不在屏内时读屏照播。

**环境**
- 本机默认 `/Applications/Xcode.app` 是 27.1 beta（27A9269，今天 `xcodebuild -version` 实测），App Store 不收它的包。所有 `xcodebuild` 显式 `DEVELOPER_DIR=/Applications/Xcode-27.1.app/Contents/Developer`（正式版 27A9275，和 CI 的 `xcode-27` 机器同一版）；归档也用它。
- iPhone 18 Pro 模拟器只有 iOS 27.0 运行时，部署目标 27.0；一次一台；UI 测试按章分次跑（1.0 时光第一、二章通关就约 200 s）。启动参数 `-noOpener` `-openerHold` `-restDelay` `-probe` `-startLevel N`（从 1 数，turn17 = 97）。
- 这台机器上还有别的重活：FoldCore 用 `swift test --filter` 按文件跑，全量只在 PR 收尾跑一次。

**CI 还该查什么**（在 `swift test`、App 构建、生成物一致之外）
1. `xcodegen generate` 后 `project.pbxproj` 无 diff。
2. UI 测试目标至少 `build-for-testing`（不跑），保证它们一直编得过。
3. 文案完整性脚本：每章 `ch.N / chHead.N / ch.N.line / letter.N.{title,body,sign,end} / paper.chN`、每关 `name / line / hint`、每张笺 `title / body` 四语齐全非空；各语 `{占位符}` 集合一致；源码里 `L10n.t("字面量")` 的键都在目录里。
4. 数据守卫：关卡 id 唯一；`ids-1.1.txt` ⊆ 现有 id；每个非暗信关恰属一章；`SlipID` 的原始值只增不减；`Volume.all` 没有 `release`（无日期锁）。
5. FoldCore 测试总时长上限（防 reply 求解器悄悄变慢）。
6. PR 行数（不含生成物）超过 600 给警告；生成物在 `.gitattributes` 里标 `linguist-generated`。
7. fold-proto 自己也要有 Actions：`node tools/check.js`、`node tools/test.js`、`node tools/trace.js --self`。原生的新鲜度 job 要能按 SHA 检出它（确认它是公开仓库）。
8. 公开仓库：密钥扫描（`.p8`、ASC Issuer / Key ID 不进仓库）。

---

## 6. 只有主人能定的
1. **三关试玩**（look18 / carry19 / first20）等 A3 重新部署之后再玩：现在的网页版在合着点格寻路（D1）上和原生不同。三关本身不受 D4 影响。
2. **`letter.20.body`**「每走一步，近两格。差一格的时候，等我一次。」和引擎实测不符（D8：折着走路叠距不变）。笺我按实测改；信是你的口吻——留作诗，还是改？
3. 卷五按现状**只有 look18 一关标 hard**，十七、二十章没有 hard / final，二十章以 easy 的尾声收卷。照搬（本计划的假设），还是 1.2 前再补关？
4. TestFlight / 提交：照旧等你的话；1.2 的预览视频：`tmp/lf-preview` 已被清掉，四语 29.5 秒版在 ByteDesk 仓库 `public/letterfold/`。
