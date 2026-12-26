import UIKit
import SwiftUI
import FoldCore

/// A level (frames final-v2-1, v2-4, a11y-b, a11y-e): only the book, the 「书」 and 「?」 icons and the level name.
struct LevelScreen: View {
    @Bindable var model: GameModel
    let router: Router
    let settings = AppSettings.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var nameFaded = false
    @State private var walkOpen = false
    @AccessibilityFocusState private var walkFocus: WalkFocus?
    /// The height of the large title above the board (accessibility sizes, extra-large squares).
    @State private var bigTitle: CGFloat = 0
    @State private var opener = false

    /// 1 while the book is shut (180°), 0 once the top page has lifted 8° (it rises through the caption's band).
    static func captionOpacity(_ angle: Double) -> Double { min(1, max(0, (angle - 172) / 6)) }

    /// The caption over an open book (vol. 5): in the middle of the larger empty band above or below it, never over a square.
    static func captionY(_ area: CGRect, board: CGRect) -> CGFloat {
        let above = board.minY - area.minY, below = area.maxY - board.maxY
        return board.height <= 0 || above >= below ? max(20, above / 2) : area.height - max(20, below / 2)
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize || settings.largeGrid
        // a wide window: the panel beside the book, which steps aside for it; the panel takes the ribbon's place
        let panel = walkOpen && !model.won, aside = panel ? model.walkPlace?.aside ?? 0 : 0
        VStack(spacing: 0) {
            TopBar(model: model, router: router, nameFaded: nameFaded && !big && !settings.contrastHigh, inline: !big, walkOpen: $walkOpen, walkFocus: $walkFocus)
            if big {
                LargeTitle(name: model.titleText, line: model.levelText.line)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bigTitle = $0 }
            }
            ZStack(alignment: .top) {
                GeometryReader { g in
                    BookView(model: model, available: g.size, covered: opener, globalLeft: Double(g.frame(in: DuoScreen.space).minX))
                        // 物件笺: the first touch on the board tucks the slip away and still lands (design-onboarding §2.2)
                        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in model.tuckSlip() })
                        .overlay(alignment: .topLeading) { SlipLayer(model: model, size: g.size, margin: settings.largeGrid ? 0 : 20, title: big ? bigTitle : 0) }
                        // the whole book at once, touches and slips with it: nothing inside knows of it
                        .animation(settings.motionReduced ? nil : .easeInOut(duration: 0.25)) { $0.offset(x: aside) }
                }
                .padding(.horizontal, settings.largeGrid ? 0 : 20)
                // 「信，送到了。」 in the space the top page left when it closed (frame v2-4); it steps aside as the book
                // opens again, so it never covers a square
                if model.caption {
                    GeometryReader { g in
                        let open = model.level.isReply && model.angle < 172   // vol. 5: met in an open book, which stays open
                        Text(L10n.tight(L10n.t(model.captionKey), size: 26))
                            .font(FontBook.shared.songti(.bold, 26, relativeTo: .title))
                            .tracking(L10n.lang.hasPrefix("en") ? 0.5 : 4)
                            .foregroundStyle(Tok.ink900)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                            .position(x: g.size.width / 2, y: open ? Self.captionY(g.frame(in: .global), board: model.boardRect) : g.size.height * 0.27)
                            // the reopened finale: the caption sits where the top page rises, so it fades out
                            // within the first few degrees of opening and back in as the book shuts (0.1 (10))
                            .opacity(open ? 1 : Self.captionOpacity(model.angle))
                    }
                    .transition(.opacity)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                }
                if settings.showButtons && !model.won && model.ribbonFits && !panel {
                    HStack { Spacer(); WalkBookmark(open: $walkOpen).accessibilityFocused($walkFocus, equals: .tab) }
                        .padding(.top, 140)
                }
                if panel {
                    if let place = model.walkPlace {
                        WalkPanel(model: model, open: $walkOpen, narrow: true, focus: $walkFocus)
                            .frame(width: WalkPanelPlace.width)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: place.onLeft ? .leading : .trailing)
                            .padding(.horizontal, WalkPanelPlace.margin)
                    } else {
                        WalkPanel(model: model, open: $walkOpen, focus: $walkFocus)
                            .padding(.top, 4)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.trailing, 8)
                    }
                }
            }
            .frame(maxHeight: .infinity)
            // the rule line floats in the larger empty band above or below the book, never over a square (b20: on 7-6
            // and twolamps it hid the bottom row); if neither band fits it, in smaller type, else over the title above
            .overlay { if let toast = model.toast ?? ToastBand.held { ToastBand(text: toast, board: model.boardRect, ribbon: settings.showButtons && !model.won && model.ribbonFits ? 140...290 : nil,
                                                                      title: big ? bigTitle : 0, bar: TopBar.sides(model)).transition(.opacity) } }
            // the toast floats over the board instead of taking layout space, so the board never moves when it
            // appears (Shuai 10/27: 「出现时 别移动游戏棋盘」)
            .overlay(alignment: .bottom) {
                VStack(spacing: 8) {
                if settings.soundMode, let a = model.lastAnnouncement { SoundCaption(text: a).allowsHitTesting(false).padding(.bottom, model.showNext && footed ? 84 : 0) }   // above the bottom row, where the two of them meet
                // the win's 下一封 knot floats too, so it never lifts the board (b19: a footer kept at its height cost
                // every board 26 pt instead); where there is a footer it takes that empty space instead, below
                if model.showNext && !footed { nextKnot.padding(.bottom, 8).transition(.opacity) }
                if model.wayBack != nil && !model.won {
                    InkLink(key: "guide.back", id: "guide.back") { model.takeWayBack() }.padding(.bottom, 8).transition(.opacity)
                }
                // 「跳过这一封」 (hint-skip): only after the whole solution was shown and still no win; quiet ink, no colour
                if model.skipOffered && !model.won && !model.showNext && model.wayBack == nil {
                    InkLink(key: "skip.offer", hint: "skip.hint", id: "skip") {
                        if let n = model.skip() { model.go(n); fadeName() } else { router.leaveLevel(chapter: model.chapter.id) }
                    }
                    .padding(.bottom, 8)
                    .transition(.opacity)
                }
                }
            }
            VStack(spacing: 8) {
                // the footer keeps the same height before and after the win (the 下一封 knot floats over the board
                // above), so nothing here ever moves a square; what the win replaces stays as invisible space
                if settings.showButtons {
                    if model.showNext { FooterButtons(model: model).hidden().accessibilityHidden(true).allowsHitTesting(false) }
                    else { FooterButtons(model: model) }
                } else if model.isTrifold {
                    // ch. 12: 「第三页」 is always here on a trifold (the crease can be taken, or says why not)
                    // after the win only its space: merely transparent, it took the taps on 「读信」 over it (20-7, won shut)
                    if model.showNext { CreaseButton(model: model).hidden().accessibilityHidden(true).allowsHitTesting(false) }
                    else { CreaseButton(model: model) }
                } else if model.hasThirdPage {
                    // always laid out on three-page levels, only shown when a flip is possible, so the board never
                    // jumps when the book closes or opens (Haoqiang 10/27: 其他提示也这样); out of the tree while
                    // hidden (an invisible stand-in keeps its space), for VoiceOver and tests
                    ZStack {
                        FlipButton(model: model).hidden().accessibilityHidden(true).allowsHitTesting(false)
                        if model.canShowFlip && !model.showNext { FlipButton(model: model).transition(.opacity) }
                    }
                    .animation(.easeInOut(duration: 0.2), value: model.canShowFlip)
                }
            }
            .frame(maxWidth: .infinity)   // 「第三页」 and 「翻」 are narrower than the button in their place
            // over the squares it would hide the two of them, met in the bottom row (20-3, 20-7)
            .overlay(alignment: .bottom) {
                // the largest text stops where the button still fits the footer: any taller and it would reach over the squares again
                if model.showNext && footed {
                    nextKnot.lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.accessibility1).fixedSize(horizontal: false, vertical: true)
                        .accessibilityShowsLargeContentViewer().transition(.opacity)
                }
            }
            .padding(.bottom, 6)
        }
        .background(TableBackground().contentShape(Rectangle()).onTapGesture { model.tuckSlip() })
        .accessibilityHidden(opener)              // the opener is modal for VoiceOver and Switch Control
        .overlay {
            if opener {
                ChapterOpener(chapter: model.chapter) {
                    withAnimation(.easeInOut(duration: AppSettings.shared.motionReduced ? 0.2 : 0.4)) { opener = false }
                    model.armSlip()   // the slip's 1.2 s count from the opener's leaving (§2.2)
                }
                .transition(.opacity)
            }
        }
        .onAppear { fadeName(); checkOpener() }
        // a wide window: VoiceOver goes to the panel as it opens and back to 「走」 as it shuts, once each is in the tree
        .onChange(of: walkOpen) { _, open in
            guard model.walkPlace != nil, !model.won, UIAccessibility.isVoiceOverRunning else { return }
            Task { try? await Task.sleep(for: .milliseconds(350)); if walkOpen == open { walkFocus = open ? .panel : .tab } }
        }
        // delivered: the panel shuts for good, or it would open by itself on the next level
        .onChange(of: model.won) { _, won in if won { walkOpen = false } }
        // the finale: 1.5 s after 「信，到了。」 the fourth letter opens (design-review-ch4 §4.5)
        .onChange(of: model.finaleLetter) { _, go in if go { router.go(.letter) } }
        .onChange(of: model.index) { _, _ in fadeName(); checkOpener() }
        .onDisappear { model.stopGhost(); if !model.finaleLetter { model.leaveLevel() } }        // no teaching moves behind the map's back
        .accessibilityAction(.escape) { router.leaveLevel(chapter: model.chapter.id) }
    }

    /// Something stands under the book while it is played (the buttons, 「第三页」, 「翻」) and leaves its space empty after the win.
    private var footed: Bool { settings.showButtons || model.isTrifold || model.hasThirdPage }
    private var nextKnot: some View {
        NextKnot(title: model.letterDue ? L10n.t("letter.read") : model.letterWaits ? L10n.t("nav.bookLabel") : model.isDark && model.nextDark == nil ? L10n.t("dark.back") : L10n.t("next")) {
            // the letter only for a whole chapter (hint-skip): with letters skipped, back to the chapter
            if model.letterDue { router.go(.letter) }
            else if model.letterWaits { router.leaveLevel(chapter: model.chapter.id) }
            else if model.isDark { if let n = model.nextDark { model.go(n); fadeName() } else { router.leaveLevel(chapter: model.chapter.id) } }
            // the next level, or (an older save with a gap) the first one not yet delivered: never past it
            else { model.go(model.isLevelOpen(model.index + 1) ? model.index + 1 : model.nextToPlay(model.chapterLevelIndices) ?? model.index + 1); fadeName() }
        }
    }

    /// 二 · 立: the first time chapter 2 opens, its opener plays once (frame 6-A). -noOpener YES skips it.
    private func checkOpener() {
        let d = UserDefaults.standard
        let key = ["stand": "opener.2", "shadow": "opener.3", "twoShades": "opener.4", "glue": "opener.5", "turn": "opener.6", "roll": "opener.9", "fro": "opener.11", "home": "opener.12",
                   "ice": "opener.13", "slide": "opener.14", "mirror": "opener.15", "spring": "opener.16", "turn17": "opener.17",
                   "ferry18": "opener.18", "wax19": "opener.19", "near20": "opener.20"][model.level.id]
        guard let key, !d.bool(forKey: key), !d.bool(forKey: "noOpener") else { return }
        d.set(true, forKey: key)
        opener = true
        model.holdSlip()
    }

    /// level.name: fades in for 1.5 s, then rests at 40% grey (100% at AX sizes and in high contrast).
    private func fadeName() {
        nameFaded = false
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeInOut(duration: 0.6)) { nameFaded = true }
        }
    }
}

/// Where VoiceOver goes as 「走」's panel opens and shuts.
enum WalkFocus { case panel, tab }

private struct TopBar: View {
    let model: GameModel
    let router: Router
    let nameFaded: Bool
    let inline: Bool
    @Binding var walkOpen: Bool
    let walkFocus: AccessibilityFocusState<WalkFocus?>.Binding
    static let height = CGFloat(TopBarFit.height), side = CGFloat(TopBarFit.button)
    /// What the buttons take on either side, and 4 pt.
    static func sides(_ model: GameModel) -> (CGFloat, CGFloat) {
        let right = 1 + (model.restartInTopBar ? 1 : 0) + (AppSettings.shared.showButtons && !model.ribbonFits ? 1 : 0)
        return (TopBarFit.margin + TopBarFit.button + TopBarFit.spacing, TopBarFit.sides(right: right) - TopBarFit.margin - TopBarFit.button - TopBarFit.spacing)
    }
    var body: some View {
        HStack(spacing: TopBarFit.spacing) {
            Button { router.leaveLevel(chapter: model.chapter.id) } label: {
                Image(systemName: "book").font(.system(size: 20, weight: .regular)).foregroundStyle(Tok.ink900)
                    .frame(width: Self.side, height: Self.side).contentShape(Rectangle())
            }
            .accessibilityLabel(L10n.t("nav.bookLabel"))
            .accessibilityIdentifier("nav.book")
            // one line at full size, else two or three (TopBarFit.Step); centred with a gap on the left that balances 「重新开始」 (not beside
            // the short tab), which a title too long for two lines gives up
            GeometryReader { g in
                if inline {
                    let window = g.size.width + TopBarFit.sides(right: 1 + (model.restartInTopBar ? 1 : 0) + (shortTab ? 1 : 0))
                    let gap: CGFloat = model.restartInTopBar && !shortTab ? TopBarFit.gap : 0
                    ViewThatFits(in: .horizontal) {
                        oneLine.modifier(TitleElement(faded: nameFaded)).padding(.leading, gap)
                        LongTitle(name: model.titleText, line: model.levelText.line, width: g.size.width - 2 * TopBarFit.inside, gap: gap, window: window, faded: nameFaded)
                    }
                    .padding(.horizontal, TopBarFit.inside).frame(width: g.size.width, height: g.size.height)
                    .modifier(TitleProbe())
                }
            }
            // 「重新开始」 without the button footer (which has its own): a quiet icon beside 「?」, shown once a move
            // has been made (0.1 (17), Haoqiang 10/25: some moves cannot be walked back without leaving the level)
            if model.restartInTopBar {
                Button { model.restart() } label: {
                    Image(systemName: "arrow.counterclockwise.circle").font(.system(size: 22, weight: .regular)).foregroundStyle(Tok.ink900)
                        .frame(width: Self.side, height: Self.side).contentShape(Rectangle())
                }
                .opacity(model.canRestart ? 1 : 0.3)
                .disabled(!model.canRestart)
                .accessibilityLabel(L10n.t("restartLabel"))
                .accessibilityHint(L10n.t("restartHint"))
                .accessibilityIdentifier("restart")
                .keyboardShortcut("r", modifiers: [])
            }
            // 「走」 as a short tab: on a phone always, on a wide window when the ribbon has no room (won, it only keeps its place, or
            // the title would shift)
            if shortTab {
                if model.won { Color.clear.frame(width: WalkBookmark.width, height: 44).accessibilityHidden(true) }
                else { WalkBookmark(open: $walkOpen, short: true).accessibilityFocused(walkFocus, equals: .tab) }
            }
            Button { model.hint() } label: {
                Image(systemName: "questionmark.circle").font(.system(size: 22, weight: .regular)).foregroundStyle(Tok.ink900)
                    .symbolEffect(.pulse, isActive: model.thinking && !AppSettings.shared.motionReduced)
                    .opacity(model.thinking && AppSettings.shared.motionReduced ? 0.5 : 1)
                    .frame(width: Self.side, height: Self.side).contentShape(Rectangle())
            }
            // hint-skip: faint (30 %) and disabled from the start, so it is known to be there; full ink once the
            // player has had time to try (stuckDelay). VoiceOver hears it as a dimmed 「提示」 that comes soon.
            .opacity(model.hintAvailable ? 1 : 0.3)
            .animation(AppSettings.shared.motionReduced ? .linear(duration: 0.2) : .easeInOut(duration: 0.8), value: model.hintAvailable)
            .disabled(!model.hintAvailable)
            .accessibilityLabel(L10n.t("hint"))
            .accessibilityValue(model.hintAvailable ? "" : L10n.t("hint.soon"))
            .accessibilityIdentifier("hint")
        }
        .padding(.horizontal, TopBarFit.margin)
        .frame(height: Self.height)
    }

    /// 「走」 is up here (won: its place still is, so the title does not change).
    private var shortTab: Bool { AppSettings.shared.showButtons && !model.ribbonFits }
    private var oneLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(model.titleText)
                .font(FontBook.shared.songti(.semibold, TopBarFit.oneLine.name, relativeTo: .headline))
            Text(L10n.tight(model.levelText.line, size: TopBarFit.oneLine.line)).font(FontBook.shared.songti(.regular, TopBarFit.oneLine.line, relativeTo: .subheadline))
        }
        .lineLimit(1)
    }
}

/// The level's name and line under the top bar (accessibility sizes, extra-large squares). It never takes more than half of the room the
/// board and it share, and is never cut: too tall, it is set in the largest text size that fits, down to `.xxxLarge` on a phone's own width, and a long press
/// shows it large. The board has a gesture of its own, below this.
private struct LargeTitle: View {
    let name: String, line: String
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        ViewThatFits(in: .vertical) {   // offered that half by the screen's VStack
            set(.accessibility5); set(.accessibility4); set(.accessibility3); set(.accessibility2); set(.accessibility1); set(.xxxLarge)
            set(.xLarge)   // only ever in a window under 375 pt (Display Zoom)
        }
        .modifier(TitleProbe())
    }
    private func set(_ largest: DynamicTypeSize) -> some View {
        VStack(alignment: .leading, spacing: TopBarFit.largeSpacing) {
            Text(name).font(FontBook.shared.songti(.semibold, TopBarFit.large.name, relativeTo: .title))
            Text(L10n.tight(line, size: TopBarFit.large.line)).font(FontBook.shared.songti(.regular, TopBarFit.large.line, relativeTo: .title2))
        }
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(...largest)
        .foregroundStyle(Tok.ink900)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, TopBarFit.largeEdge).padding(.bottom, TopBarFit.largeBelow)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("level.title")
        .modifier(ShownLarge(on: size > largest, text: name + "\n" + line))
    }
}

/// A long press shows the text large (Large Content Viewer), where it is set smaller than the text size asks for.
private struct ShownLarge: ViewModifier {
    let on: Bool, text: String
    func body(content: Content) -> some View {
        if on { content.contentShape(Rectangle()).accessibilityShowsLargeContentViewer { Text(text) } } else { content }
    }
}

/// The level's name and line as one run of text over two or three lines, centred, inside the top bar's 48 pt.
private struct LongTitle: View {
    let name: String, line: String, width: CGFloat, gap: CGFloat, window: CGFloat, faded: Bool
    var body: some View { Sized(title: self).dynamicTypeSize(...DynamicTypeSize.xLarge) }

    /// Inside the cap, so that the sizes stop growing with it.
    private struct Sized: View {
        let title: LongTitle
        @ScaledMetric(relativeTo: .subheadline) private var size = TopBarFit.manyLines.name
        @ScaledMetric(relativeTo: .subheadline) private var small = TopBarFit.manyLines.line
        /// The system's Bold Text: the sentence is measured and drawn in the bold face, not made bolder afterwards.
        @Environment(\.legibilityWeight) private var weight
        var body: some View {
            let _ = FontBook.shared.songtiReady   // set anew once Songti is there
            // measured, not left to ViewThatFits: a text that may wrap and shrink fits any width in its eyes
            let step = TopBarFit.step(gap: title.gap > 0) {
                TopBarFit.twoLines(name: title.name, size: size, line: title.line, lineSize: small, lang: L10n.lang, width: title.width - ($0 ? title.gap : 0), boldText: weight == .bold)
            }
            Text(run).environment(\.legibilityWeight, .regular).multilineTextAlignment(.center).lineLimit(step.lines).minimumScaleFactor(step.smallest(window: title.window))
                .accessibilityRepresentation { HStack { Text(title.name); Text(title.line) } }   // read as the two texts of one line are, joined the language's way
                .modifier(TitleElement(faded: title.faded))
                .padding(.leading, step == .twoBesideGap ? title.gap : 0)
        }
        private var run: AttributedString {
            var n = AttributedString(title.name + " "), l = L10n.tight(title.line, size: small)
            n.font = Font(TopBarFit.font(L10n.lang, bold: true, size: size)); l.font = Font(TopBarFit.font(L10n.lang, bold: weight == .bold, size: small))
            return n + l
        }
    }
}

/// The title in the top bar, however many lines: its ink, and one heading to VoiceOver.
private struct TitleElement: ViewModifier {
    let faded: Bool
    func body(content: Content) -> some View {
        content.foregroundStyle(Tok.ink900.opacity(faded ? 0.4 : 1))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("level.name")
    }
}

/// Under `-probe YES` an element `probe.title` says how the title is drawn: whole or cut short with 「…」 (its label is whole always), on how
/// many lines, and how tall its letters are.
private struct TitleProbe: ViewModifier {
    func body(content: Content) -> some View {
        if UserDefaults.standard.bool(forKey: "probe") {
            content.overlayPreferenceValue(Text.LayoutKey.self, alignment: .topLeading) { texts in
                Color.clear.frame(width: 2, height: 2).accessibilityElement().accessibilityIdentifier("probe.title")
                    .accessibilityValue(Self.said(texts.map(\.layout)))
            }
        } else { content }
    }
    private static func said(_ texts: [Text.Layout]) -> String {
        let ink = texts.first?.first?.typographicBounds.ascent ?? 0
        return "\(texts.contains(where: \.isTruncated) ? "cut" : "whole");lines=\(texts.map(\.count).max() ?? 0);ascent=\(String(format: "%.1f", ink))"
    }
}

/// 「跳过这一封 ›」 and the 「?」's way back: Songti 15, ink.700, a dotted underline (as the map's 物件笺 link), 44 pt to touch.
private struct InkLink: View {
    let key: String
    var hint: String?
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(L10n.t(key) + " ›").multilineTextAlignment(.center).font(FontBook.shared.songti(.regular, 15, relativeTo: .subheadline)).foregroundStyle(Tok.ink700)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) { HLine().stroke(Tok.ink700, style: StrokeStyle(lineWidth: 1, dash: [1.5, 2.5])).frame(height: 1) }
                .padding(.horizontal, 12)
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t(key))
        .accessibilityHint(hint.map { L10n.t($0) } ?? "")
        .accessibilityIdentifier(id)
    }
}

extension GameModel {
    /// 「重新开始」 sits in the top bar without the button footer, and also where the footer is already full (Lean and
    /// 「翻」 in a chapter-6 book: an eighth button would be under 44 pt wide on a 390 pt phone, Codex review 17).
    var restartInTopBar: Bool { !AppSettings.shared.showButtons || (canLean && (hasThirdPage || isTrifold)) }
}

/// The footer of buttons, only for assistive tech or Settings › Button control (frame a11y-e1): five buttons,
/// 15° steps, no precision, no timing. They are also the board's custom actions.
/// A word under every glyph, or under none where one of them has no room (FooterFit), and none at the accessibility sizes: there the
/// glyphs are large, and a long press shows glyph and word larger still. The plate is 64 pt high whatever it holds.
private struct FooterButtons: View {
    let model: GameModel
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        GeometryReader { g in
            Row(model: model, titles: titles, width: g.size.width, words: !typeSize.isAccessibilitySize).dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .frame(height: FooterFit.height)
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(20_000)
    }

    /// The buttons' words, in order.
    private var titles: [String] {
        (["foldMore", "foldLess"] + (model.canLean ? ["pre.lean"] : []) + ["closeAll", "openAll"] + (model.hasThirdPage ? ["pre.flip"] : []) + (model.isTrifold ? ["pre.third"] : [])
            + ["undo"] + (model.restartInTopBar ? [] : ["restart"])).map { L10n.t($0) }
    }

    /// Inside the cap, so that the words stop growing with it.
    private struct Row: View {
        let model: GameModel, titles: [String], width: Double, words: Bool
        @ScaledMetric(relativeTo: .footnote) private var size = FooterFit.size
        @Environment(\.legibilityWeight) private var weight
        var body: some View {
            let set = !words ? nil : FooterFit.set(titles, lang: L10n.lang, room: FooterFit.room(width, count: titles.count), size: max(FooterFit.leastSize, size)) {
                ($0 as NSString).size(withAttributes: [.font: ToastFit.font($1, boldText: weight == .bold)]).width
            }
            let word = { (key: String) in set.flatMap { s in titles.firstIndex(of: L10n.t(key)).map { FooterWord(text: s.lines[$0].joined(separator: "\n"), font: Font(ToastFit.font(s.size, boldText: weight == .bold))) } } }
            HStack(spacing: FooterFit.spacing) {
                FooterButton(glyph: "−", title: L10n.t("foldMore"), word: word("foldMore"), label: L10n.t("foldMoreLabel"), id: "fold.more") { model.foldBy(1) }
                FooterButton(glyph: "+", title: L10n.t("foldLess"), word: word("foldLess"), label: L10n.t("foldLessLabel"), id: "fold.less") { model.foldBy(-1) }
                if model.canLean {
                    FooterButton(glyph: "⟋", title: L10n.t("pre.lean"), word: word("pre.lean"), label: L10n.t("pre.leanLabel"), id: "fold.lean") { model.lean() }
                }
                FooterButton(glyph: "⊓", title: L10n.t("closeAll"), word: word("closeAll"), label: L10n.t("closeAllLabel"), id: "fold.close") { model.foldTo(180) }
                FooterButton(glyph: "⊔", title: L10n.t("openAll"), word: word("openAll"), label: L10n.t("openAllLabel"), id: "fold.open") { model.foldTo(0) }
                if model.hasThirdPage {
                    // 「翻」 in a three-page book: always here, so the refusal (open / on the leaf) can be heard
                    FooterButton(glyph: "⇋", title: L10n.t("pre.flip"), word: word("pre.flip"), label: L10n.t("pre.flip"), id: "flip") { model.flipBook() }
                        .accessibilityHint(L10n.t("flip.hint"))
                        .keyboardShortcut("t", modifiers: [])
                }
                if model.isTrifold {
                    // ch. 12: the other crease (main.js #btn-crease, aria-pressed while the third page's own is in hand)
                    FooterButton(glyph: "⫽", title: L10n.t("pre.third"), word: word("pre.third"), label: L10n.t("pre.thirdLabel"), id: "crease") { model.switchCrease() }
                        .accessibilityAddTraits(model.onFlap ? .isSelected : [])
                        .keyboardShortcut("p", modifiers: [])
                }
                FooterButton(glyph: "↺", title: L10n.t("undo"), word: word("undo"), label: L10n.t("undo"), id: "undo") { model.undo() }
                    .disabled(!model.canUndo)
                // 「重新开始」 (0.1 (17)): undoable, so no confirmation; disabled until the first move
                if !model.restartInTopBar {
                    FooterButton(glyph: "", symbol: "arrow.counterclockwise.circle", title: L10n.t("restart"), word: word("restart"), label: L10n.t("restartLabel"), id: "restart") { model.restart() }
                        .disabled(!model.canRestart)
                        .accessibilityHint(L10n.t("restartHint"))
                        .keyboardShortcut("r", modifiers: [])
                }
            }
            .padding(FooterFit.inside)
            .background(RoundedRectangle(cornerRadius: 14).fill(Tok.footer).shadow(color: .black.opacity(0.08), radius: 6, y: 2))
            .modifier(FooterProbe(words: set != nil))
            .padding(.horizontal, FooterFit.edge)
        }
    }
}

/// Under `-probe YES` an element `probe.footer` says whether the footer has its words, and that SwiftUI cuts none of them.
private struct FooterProbe: ViewModifier {
    let words: Bool
    func body(content: Content) -> some View {
        if UserDefaults.standard.bool(forKey: "probe") {
            content.overlayPreferenceValue(Text.LayoutKey.self, alignment: .topLeading) { texts in
                Color.clear.frame(width: 2, height: 2).accessibilityElement().accessibilityIdentifier("probe.footer")
                    .accessibilityValue("\(words ? "words" : "glyphs");\(texts.contains { $0.layout.isTruncated } ? "cut" : "whole")")
            }
        } else { content }
    }
}

/// 「第三页」 (vol. 3 ch. 12, main.js #btn-crease): under every trifold's book — takes hold of the other crease. Inked
/// solid while the third page's own crease is in hand (aria-pressed), outlined while the book's is.
private struct CreaseButton: View {
    let model: GameModel
    @Environment(\.highContrast) private var hc
    var body: some View {
        let on = model.onFlap
        Button { model.switchCrease() } label: {
            HStack(spacing: 8) {
                Text("⫽").font(.system(size: 17, weight: .semibold))
                Text(L10n.t("pre.third")).font(FontBook.shared.songti(.bold, 20, relativeTo: .title3)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(on ? (hc ? Tok.hcPaper : Tok.paperNew) : Tok.ink900)
            .padding(.horizontal, 26)
            .frame(minHeight: 48)
            .background(Capsule().fill(on ? (hc ? Tok.hcInk : Tok.ink900) : Tok.footer).shadow(color: .black.opacity(hc ? 0 : 0.10), radius: 5, y: 2))
            .overlay(Capsule().stroke(Tok.ink900.opacity(hc ? 1 : 0.55), lineWidth: hc ? 2 : 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("p", modifiers: [])
        .accessibilityLabel(L10n.t("pre.thirdLabel"))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("crease")
        .padding(.bottom, 4)
    }
}

/// 「翻」 (vol. 2 ch. 6): an ink-on-paper button under the shut book of a three-page level.
private struct FlipButton: View {
    let model: GameModel
    var body: some View {
        Button { model.flipBook() } label: {
            HStack(spacing: 8) {
                Text("⇋").font(.system(size: 17, weight: .semibold))
                Text(L10n.t("pre.flip")).font(FontBook.shared.songti(.bold, 20, relativeTo: .title3))
            }
            .foregroundStyle(Tok.ink900)
            .padding(.horizontal, 26)
            .frame(minHeight: 48)
            .background(Capsule().fill(Tok.footer).shadow(color: .black.opacity(0.10), radius: 5, y: 2))
            .overlay(Capsule().stroke(Tok.ink900.opacity(0.55), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("t", modifiers: [])
        .accessibilityLabel(L10n.t("pre.flip"))
        .accessibilityHint(L10n.t("flip.hint"))
        .accessibilityIdentifier("flip")
        .padding(.bottom, 4)
    }
}

/// A button's word as FooterFit has set it, its lines broken already.
private struct FooterWord { let text: String, font: Font }

private struct FooterButton: View {
    let glyph: String
    /// An SF Symbol drawn in place of the glyph, at the glyph's size and weight.
    var symbol: String? = nil
    let title: String
    /// nil: the glyph alone, larger.
    let word: FooterWord?
    let label: String, id: String
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            VStack(spacing: word?.text.contains("\n") == true ? 0 : 2) {
                sign(word == nil ? 30 : 17).frame(height: word == nil ? 36 : 20.5)
                if let word { Text(word.text).font(word.font).environment(\.legibilityWeight, .regular).multilineTextAlignment(.center).lineLimit(2).fixedSize() }
            }
            .foregroundStyle(Tok.ink900.opacity(enabled ? 1 : 0.35))
            .frame(maxWidth: .infinity, minHeight: FooterFit.button, maxHeight: FooterFit.button)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
        .accessibilityInputLabels([label, title])
        .accessibilityShowsLargeContentViewer { sign(60); Text(title) }
    }
    @ViewBuilder private func sign(_ size: Double) -> some View {
        if let symbol { Image(systemName: symbol).font(.system(size: size, weight: .semibold)) } else { Text(glyph).font(.system(size: size, weight: .semibold)) }
    }
}

/// 「走」: a bookmark in the book (30 × 150 visible, 44 × 150 to touch); `short` in the top bar (30 × 44, 44 × 44 to touch).
struct WalkBookmark: View {
    static let width = CGFloat(TopBarFit.button)
    @Binding var open: Bool
    var short = false
    var body: some View {
        Button { open.toggle() } label: {
            ZStack(alignment: .top) {
                BookmarkShape().fill(Tok.ink900).frame(width: 30, height: short ? 44 : 150)
                VStack(spacing: 4) {
                    Text(L10n.t("walk.tab")).font(FontBook.shared.songti(.bold, 17)).foregroundStyle(Tok.paperNew)
                        .lineLimit(1).minimumScaleFactor(0.4).frame(width: 26)
                        .dynamicTypeSize(...DynamicTypeSize.large)   // the ribbon keeps its width: larger letters only turned into 「…」
                    if !short { Circle().fill(Tok.paperNew.opacity(0.6)).frame(width: 3, height: 3) }
                }
                .padding(.top, short ? 5 : 44)
            }
            .frame(width: Self.width, height: short ? 44 : 150)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t("walk.tab"))
        .accessibilityIdentifier("walk.tab")
        .accessibilityAddTraits(open ? .isSelected : [])
        .accessibilitySortPriority(15_000)
    }
}

nonisolated struct BookmarkShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY - 14))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath()
        return p
    }
}

struct WalkPanel: View {
    let model: GameModel
    @Binding var open: Bool
    /// Beside the book in a wide window: 200 pt across, and a title that keeps to its line.
    var narrow = false
    var focus: AccessibilityFocusState<WalkFocus?>.Binding?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("walk.title")).font(.subheadline.weight(.semibold)).foregroundStyle(Tok.ink900)
                    .lineLimit(narrow ? 1 : nil).minimumScaleFactor(narrow ? 0.6 : 1)
                    .modifier(WalkFocused(focus: focus))
                Spacer(minLength: 8)
                // a visible way out of the panel for Switch Control and touch (not only the escape gesture)
                Button { open = false } label: {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(Tok.ink700)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t("walk.close"))
                .accessibilityIdentifier("walk.close")
                .padding(.vertical, -10).padding(.trailing, -10)
            }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow { Color.clear.frame(width: 52, height: 1); arrow(.up, "arrow.up", "stepUp"); Color.clear.frame(width: 52, height: 1) }
                GridRow {
                    arrow(.left, "arrow.left", "stepLeft")
                    Text(L10n.t("walk.one")).font(.caption).foregroundStyle(Tok.ink600).frame(width: 52)
                    arrow(.right, "arrow.right", "stepRight")
                }
                GridRow { Color.clear.frame(width: 52, height: 1); arrow(.down, "arrow.down", "stepDown"); Color.clear.frame(width: 52, height: 1) }
            }
            HStack(spacing: 8) {
                panelButton(L10n.t("bb.row"), L10n.t("bb.rowLabel"), "walk.row") { model.hearRow() }
                panelButton(L10n.t("bb.where"), L10n.t("bb.whereLabel"), "walk.where") { model.whereAmI() }
            }
        }
        .dynamicTypeSize(...(narrow ? DynamicTypeSize.accessibility1 : .accessibility5))   // larger words do not fit 200 pt
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Tok.panel).shadow(color: .black.opacity(0.15), radius: 12, y: 4))
        .overlay(alignment: .topLeading) {
            if UserDefaults.standard.bool(forKey: "probe") {   // the panel is modal: the UI tests see the book behind it only from here
                Color.clear.frame(width: 2, height: 2).accessibilityElement().accessibilityIdentifier("probe.panel")
                    .accessibilityValue(String(format: "%.1f %.1f %.1f %.1f \(model.shownAngle) \(model.loss == nil ? 0 : 1)", model.boardRect.minX, model.boardRect.minY, model.boardRect.maxX, model.boardRect.maxY))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("walk.panel")
        .accessibilityAction(.escape) { open = false }
    }

    private func arrow(_ d: Spread.Direction, _ symbol: String, _ key: String) -> some View {
        Button { model.step(d) } label: {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Tok.ink900)
                .frame(width: 52, height: 48)
                .background(RoundedRectangle(cornerRadius: 10).fill(Tok.keycap))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t(key))
        .accessibilityIdentifier("step.\(d.rawValue)")
    }

    private func panelButton(_ title: String, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline).foregroundStyle(Tok.ink900).lineLimit(1).minimumScaleFactor(0.7)
                .frame(minWidth: 80, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 10).fill(Tok.keycap))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.spokenText(label))   // 听一行: 行 read háng (IPA hint)
        .accessibilityIdentifier(id)
    }
}

private struct WalkFocused: ViewModifier {
    let focus: AccessibilityFocusState<WalkFocus?>.Binding?
    func body(content: Content) -> some View { if let focus { content.accessibilityFocused(focus, equals: .panel) } else { content } }
}

/// Sound mode, for a sighted helper (frame a11y-d, basic): the last announcement as a caption.
struct SoundCaption: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.t("caption.label") + " · " + L10n.t("audioBadge")).font(.caption.weight(.semibold)).foregroundStyle(Tok.paperNew.opacity(0.7))
            Text("「\(text)」").font(FontBook.shared.songti(.regular, 17)).foregroundStyle(Tok.paperNew)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Tok.ink900))
        .padding(.horizontal, 16)
        .accessibilityHidden(true)
    }
}

/// After the aha: a knot at the end of the thread takes you on.
struct NextKnot: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Knot(color: Tok.thread)
                Text(title + " →").font(FontBook.shared.songti(.bold, 19, relativeTo: .headline)).foregroundStyle(Tok.ink900)
            }
            .padding(.horizontal, 22).frame(minHeight: 52)
            .background(Capsule().fill(Tok.paperNew).shadow(color: .black.opacity(0.1), radius: 6, y: 2))
            .overlay(Capsule().stroke(Tok.ink900.opacity(0.15), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("win.next")
    }
}

/// Frame 6-A: the chapter numeral, its one-glyph name and its line; the new paper wipes in from the top-left corner
/// (600 ms ease-in-out). Tap to skip; it leaves by itself after 2.6 s. Vol. 2 (frame v2c1-opener, review-v2c1 ①):
/// the volume's name 「翻页」 small above 「五」, book one's old paper wiped by letter paper, the line fading in 400 ms
/// after the wipe; reduce motion: a 200 ms cross-fade instead of the wipe.
private struct ChapterOpener: View {
    let chapter: Chapter
    let done: () -> Void
    @State private var wipe = 0.0
    @State private var lineShown = false
    var body: some View {
        let rm = AppSettings.shared.motionReduced
        let cjk = L10n.lang.hasPrefix("zh") || L10n.lang.hasPrefix("ja")
        let book2 = chapter.volume >= 2, book3 = chapter.volume == 3, book4 = chapter.volume == 4, book5 = chapter.volume == 5
        // a new book's paper: 卷二 old paper → letter paper; 卷三 letter paper → card (design-review-vol3-art §3.6);
        // 卷四 card → vellum (design-vol4.md §3)
        // 卷五 vellum → 回信笺
        let newPaper = book5 ? PaperState.reply.color : book4 ? Tok.paperVellum : book3 ? Tok.paperCard : Tok.paperLetter
        ZStack {
            PaperSurface(color: book5 ? Tok.paperVellum : book4 ? Tok.paperCard : book3 ? Tok.paperLetter : book2 ? PaperState.aged.color : Tok.paperNew).ignoresSafeArea()
            if book2 && rm {
                PaperSurface(color: newPaper).ignoresSafeArea().opacity(wipe)
            } else {
                PaperSurface(color: book2 ? newPaper : chapter.id >= 4 ? PaperState.chapter4.color : chapter.id == 3 ? PaperState.chapter3.color : PaperState.chapter2.color).ignoresSafeArea()
                    .mask(WipeShape(progress: wipe).ignoresSafeArea())
            }
            VStack(spacing: 18) {
                if book2 {
                    HStack(spacing: 10) {
                        Rectangle().fill(Tok.ink600.opacity(0.6)).frame(width: 22, height: 1)
                        Text(book5 ? L10n.t("map.book5") + " · " + L10n.t("vol.5") : book4 ? L10n.t("map.book4") + " · " + L10n.t("vol.4") : book3 ? L10n.t("map.book3") + " · " + L10n.t("vol.3") : L10n.t("vol.2")).font(FontBook.shared.songti(.regular, 15, relativeTo: .subheadline)).foregroundStyle(Tok.ink700).tracking(cjk ? 4 : 0.5)
                        Rectangle().fill(Tok.ink600.opacity(0.6)).frame(width: 22, height: 1)
                    }
                }
                Text(chapter.numeral).font(FontBook.shared.songti(.bold, 30, relativeTo: .title)).foregroundStyle(Tok.ink900)
                Text(chapter.name).font(cjk ? FontBook.shared.songti(.black, 150, relativeTo: .largeTitle) : FontBook.shared.songti(.bold, 52, relativeTo: .largeTitle))
                    .foregroundStyle(Tok.ink900).lineLimit(1).minimumScaleFactor(0.4)
                Text(L10n.tight(L10n.t("ch.\(chapter.id).line"), size: 19)).font(FontBook.shared.songti(.regular, 19, relativeTo: .title3))
                    .foregroundStyle(Tok.ink700).multilineTextAlignment(.center)
                    .opacity(book2 && !lineShown ? 0 : 1)
                if chapter.id == 3 { LampBook().frame(width: 150, height: 120).padding(.top, 22).accessibilityHidden(true) }
                if chapter.id == 4 { WornBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                // 十一 · 来回: the book stands up and lies back down (design-ch11 §8.4), not the still standing book
                // 十三 · 冰: a page leaning over the ice; outside the shadow it fogs, one square melts (Chapter13Marks.swift)
                // 十四 · 滑: the stone slides the length of the ice and sinks in the water, which is paper (Chapter14Marks.swift)
                // 十五 · 镜: the shadow lands on the mirror and the column goes dark at once; 十六 · 融: the river thaws (Chapter15Marks.swift)
                // 十七 · 应: you take one step away, and the lamp on the far bank moves (Chapter17Book.swift)
                // 十八 · 渡, 十九 · 封, 二十 · 寄: her on the shadow, the wax, the wax that holds (Volume5Books.swift)
                if chapter.id == 20 { SendBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 19 { SealBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 18 { FerryBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 17 { ReplyBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 16 { SpringBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 15 { MirrorBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 14 { SlideBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 13 { IceBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if chapter.id == 11 { FroBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                // 十二 · 三折: the third leaf folds in, then the book shuts (Chapter12Marks.swift)
                else if chapter.id == 12 { TrifoldBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if book3 { StandBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
                else if book2 { LetterBook().frame(width: 150, height: 150).padding(.top, 22).accessibilityHidden(true) }
            }
            .padding(.horizontal, 24)
        }
        .contentShape(Rectangle())
        .onTapGesture { done() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("ch.label", ["n": chapter.id, "name": chapter.name]) + L10n.t("sep") + L10n.t("ch.\(chapter.id).line"))
        .accessibilityValue(OpenerProbe.shared.said)   // empty but for the UI tests
        .accessibilityAddTraits([.isHeader, .isButton])
        .accessibilityAction { done() }
        .accessibilityIdentifier("chapter.opener")
        .onAppear {
            withAnimation(rm ? .linear(duration: 0.2) : .easeInOut(duration: 0.6)) { wipe = 1 }
            withAnimation(.easeOut(duration: 0.4).delay(rm ? 0.2 : 1.0)) { lineShown = true }
            UIAccessibility.post(notification: .screenChanged, argument: nil)
            // VoiceOver users dismiss it themselves (activate), so it is never missed
            // -openerHold YES (screenshots): it stays until tapped
            if !UIAccessibility.isVoiceOverRunning && !UserDefaults.standard.bool(forKey: "openerHold") { DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { done() } }
        }
    }
}

/// 三 · 影's small book (frame 8-1): leaning at 50°, the top page lit from behind, one stone's shadow on the page below.
private struct LampBook: View {
    @Environment(\.highContrast) private var hc
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, t = w * 0.17
            ZStack(alignment: .topLeading) {
                // the bottom page
                Rectangle().fill(PaperState.chapter3.color.mix(with: Color(hex: 0x8A7A62), by: 0.06))
                    .frame(width: w * 0.84, height: h * 0.56).offset(x: w * 0.08, y: h * 0.40)
                    .shadow(color: .black.opacity(hc ? 0 : 0.12), radius: 4, y: 2)
                // a row of squares; the middle one is a gap covered by the stone's shadow
                ForEach(0..<3, id: \.self) { i in
                    let x = w * 0.5 + (Double(i) - 1) * t * 1.15 - t / 2
                    Group {
                        if i == 1 { ShadeMark(size: t) } else { PathTile(size: t, paper: .chapter3) }
                    }
                    .frame(width: t, height: t).offset(x: x, y: h * 0.47)
                }
                // the top page, leaning towards us: its back, warm with the lamp behind it, the stone a cut-out
                Path { p in p.addLines([CGPoint(x: w * 0.04, y: h * 0.40), CGPoint(x: w * 0.96, y: h * 0.40), CGPoint(x: w * 0.86, y: h * 0.06), CGPoint(x: w * 0.14, y: h * 0.06)]); p.closeSubpath() }
                    .fill(PaperState.chapter3.color.opacity(hc ? 1 : 0.9))
                    .overlay(hc ? nil : RadialGradient(colors: [Tok.lamp.opacity(0.75), .clear], center: UnitPoint(x: 0.5, y: 0.2), startRadius: 0, endRadius: w * 0.5)
                        .mask(Path { p in p.addLines([CGPoint(x: w * 0.04, y: h * 0.40), CGPoint(x: w * 0.96, y: h * 0.40), CGPoint(x: w * 0.86, y: h * 0.06), CGPoint(x: w * 0.14, y: h * 0.06)]); p.closeSubpath() }))
                    .overlay(Path { p in p.addLines([CGPoint(x: w * 0.04, y: h * 0.40), CGPoint(x: w * 0.96, y: h * 0.40), CGPoint(x: w * 0.86, y: h * 0.06), CGPoint(x: w * 0.14, y: h * 0.06)]); p.closeSubpath() }
                        .stroke(hc ? Tok.hcInk : Tok.edgeLower.opacity(0.5), lineWidth: hc ? 1.5 : 0.75))
                StoneSilhouette(size: t).position(x: w * 0.5, y: h * 0.30)
            }
        }
    }
}

/// 四 · 岸's small book (frame ch4-opener): lying flat, old paper, the crease gone white with folding.
private struct WornBook: View {
    @Environment(\.highContrast) private var hc
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            VStack(spacing: 0) {
                Rectangle().fill(hc ? Tok.hcPaper : PaperState.chapter4.color.mix(with: .white, by: 0.08))
                Rectangle().fill(hc ? Tok.hcPaper : PaperState.chapter4.color.mix(with: Color(hex: 0x8A7A62), by: 0.05))
            }
            .overlay(Rectangle().strokeBorder(hc ? Tok.hcInk : Tok.edgeLower.opacity(0.35), lineWidth: hc ? 1.5 : 0.75))
            .overlay {
                if hc { Rectangle().stroke(Tok.hcInk, style: StrokeStyle(lineWidth: 1, dash: [4, 3])).frame(height: 1) }
                else { Rectangle().fill(.white.opacity(0.95)).frame(height: 3).blur(radius: 0.8) }
            }
            .frame(width: w, height: h)
            .shadow(color: .black.opacity(hc ? 0 : 0.14), radius: 6, y: 4)
        }
    }
}

/// 五 · 胶's small book (frame v2c1-opener): lying flat, letter paper with its printed grid, one drop of glue
/// in the bottom-right square.
private struct LetterBook: View {
    @Environment(\.highContrast) private var hc
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, cols = 8, rows = 3
            let t = (w - 12) / Double(cols)
            VStack(spacing: 0) {
                ForEach(0..<2, id: \.self) { half in
                    ZStack(alignment: .topLeading) {
                        Rectangle().fill(hc ? Tok.hcPaper : Tok.paperLetter.mix(with: half == 0 ? .white : Color(hex: 0x8A7A62), by: half == 0 ? 0.3 : 0.04))
                        if !hc { RuledGrid(tile: t - 2, gap: 2, pad: 6, across: cols, down: rows, opacity: 0.22) }
                        if half == 1 {
                            GlueMark(size: t * 1.05).position(x: 6 + (Double(cols) - 0.5) * t, y: 6 + (Double(rows) - 0.5) * t)
                        }
                    }
                    .frame(height: h / 2)
                }
            }
            .overlay(Rectangle().strokeBorder(hc ? Tok.hcInk : Tok.edgeLower.opacity(0.35), lineWidth: hc ? 1.5 : 0.75))
            .overlay { Rectangle().fill(hc ? Tok.hcInk : Tok.ink900.opacity(0.18)).frame(height: hc ? 1.5 : 0.8) }
            .frame(width: w, height: h)
            .shadow(color: .black.opacity(hc ? 0 : 0.14), radius: 6, y: 4)
        }
    }
}

nonisolated struct WipeShape: Shape {
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    func path(in r: CGRect) -> Path {
        let s = (r.width + r.height) * progress
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + s, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + s)); p.closeSubpath()
        return p
    }
}

/// The rule-hint toast, where ToastFit puts it: beside the squares if it can.
private struct ToastBand: View {
    /// `-toastKey <key>`, for the UI tests: that text, all the time.
    static let held = UserDefaults.standard.string(forKey: "toastKey").map { L10n.t($0) }
    let text: String
    let board: CGRect
    /// The 「走」 ribbon on the trailing edge, top to bottom: a line beside it keeps clear of it.
    var ribbon: ClosedRange<Double>?
    /// What stands between the top bar and the board's area (the large title).
    var title: CGFloat = 0
    /// What the bar's buttons take on the left and on the right.
    var bar: (CGFloat, CGFloat) = (0, 0)
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        GeometryReader { g in
            let area = g.frame(in: .global), known = board.height > 0, bold = weight == .bold
            let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))
            let at = ToastFit.spot(above: known ? max(0, board.minY - area.minY) : 0, below: known ? max(0, area.maxY - board.maxY) : g.size.height, height: g.size.height, title: title,
                                   width: g.size.width, bar: (Double(bar.0), Double(bar.1)), ribbon: ribbon, callout: UIFont.preferredFont(forTextStyle: .callout, compatibleWith: traits).pointSize,
                                   footnote: UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traits).pointSize) {
                ToastFit.broken(text, lang: L10n.lang, size: $0, width: $1, boldText: bold)?.count
            }
            let pad = ToastFit.padding(compact: at.compact), wide = g.size.width - at.left - at.right
            let lines = ToastFit.broken(text, lang: L10n.lang, size: at.size, width: wide - 2 * pad.h, boldText: bold) ?? [text]
            Text(lines.joined(separator: "\n")).font(Font(ToastFit.font(at.size, boldText: bold))).environment(\.legibilityWeight, .regular).foregroundStyle(Tok.paperNew).multilineTextAlignment(.center)
                .fixedSize()
                .padding(.horizontal, pad.h).frame(height: at.height)
                .background(RoundedRectangle(cornerRadius: at.compact ? 10 : 14).fill(Tok.ink900.opacity(0.94)))
                .accessibilityHidden(true)   // already announced
                .modifier(ToastProbe(value: "\(at.place.rawValue);\(at.size);\(at.lines)"))
                .position(x: at.left + wide / 2, y: at.top + at.height / 2)
        }
        .allowsHitTesting(false)     // a rule line never eats a tap
    }
}

/// Under `-probe YES` the toast's bubble is an element `toast.bubble` (the UI tests check it covers no square).
private struct ToastProbe: ViewModifier {
    let value: String
    func body(content: Content) -> some View {
        if UserDefaults.standard.bool(forKey: "probe") { content.accessibilityElement(children: .combine).accessibilityIdentifier("toast.bubble").accessibilityValue(value).accessibilityHidden(false) }
        else { content }
    }
}
