import SwiftUI
import FoldCore

/// The Christmas card 《半棵树》 (docs/xmas-1.1.1.md): its own cover, four levels in a row, the closing picture. It opens where it
/// was left: the cover at first, then the first level not yet solved, and once all four are, the closing picture.
struct CardView: View {
    let router: Router
    let model: GameModel
    private enum Stage { case cover, play, end }
    @State private var stage: Stage
    /// Where a level's title and line end.
    @State private var words = 0.0

    init(router: Router, model: GameModel) {
        self.router = router; self.model = model
        let p = CardProgress.shared
        _stage = State(initialValue: p.finished ? .end : p.played || router.cardOnLevel ? .play : .cover)
    }

    var body: some View {
        ZStack {
            Night.table.ignoresSafeArea()
            Flakes(clear: stage == .play ? words : 0)
            switch stage {
            case .cover: CardCover(close: router.closeCard) { play(from: 0) }.transition(.opacity)
            case .play: CardLevel(model: model, words: $words, close: router.closeCard).transition(.opacity)
            case .end: CardEnding(ribbon: CardProgress.shared.ribbon, close: router.closeCard) { play(from: 0) }.transition(.opacity)
            }
        }
        .onAppear {
            model.takeOut()
            router.cardOnLevel = false
            #if DEBUG
            if debugStart() { return }
            #endif
            if stage == .play { model.go(first) }
        }
        .onDisappear { model.putAway() }
        .onChange(of: model.cardDone) { _, done in if done { turn(to: .end) } }
        .accessibilityAction(.escape) { router.closeCard() }
        #if DEBUG
        .overlay(alignment: .topLeading) { if UserDefaults.standard.bool(forKey: "probe") { CardProbe(model: model) } }
        #endif
    }

    private var first: Int { model.pack.levels.firstIndex { !CardProgress.shared.solved.contains($0.id) } ?? 0 }
    private func play(from i: Int) { model.go(i); turn(to: .play) }
    private func turn(to s: Stage) { withAnimation(AppSettings.shared.motionReduced ? .linear(duration: 0.2) : .easeInOut(duration: 0.8)) { stage = s } }

    #if DEBUG
    /// Screenshots: -cardLevel <1…4>, with -cardReplay <k>: its solution played up to state k; -cardEnd YES: the closing picture.
    private func debugStart() -> Bool {
        let d = UserDefaults.standard
        if d.bool(forKey: "cardEnd") { stage = .end; return true }
        guard d.integer(forKey: "cardLevel") > 0 else { return false }
        stage = .play
        model.go(d.integer(forKey: "cardLevel") - 1)
        model.replay(to: d.integer(forKey: "cardReplay"))
        return true
    }
    #endif
}

/// 「书」: out of the card, to where it was opened from.
private struct BackToBook: View {
    let close: () -> Void
    var body: some View {
        Button(action: close) {
            Image(systemName: "book").font(.system(size: 20, weight: .regular)).foregroundStyle(Tok.ink900)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(L10n.t("nav.bookLabel"))
        .accessibilityIdentifier("card.back")
    }
}

/// The card's one white button.
private struct CardButton: View {
    let title: String, id: String
    var glow = false
    var width = 160.0
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(FontBook.shared.songti(.bold, 19, relativeTo: .headline)).foregroundStyle(CardInk.buttonText)
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, 28).padding(.vertical, 10)
                .frame(minWidth: width, minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 25).fill(CardInk.button))
                .overlay { if glow { RoundedRectangle(cornerRadius: 29).stroke(Night.lamp, lineWidth: 4).padding(-4).shadow(color: Night.lamp, radius: 12) } }
                .contentShape(RoundedRectangle(cornerRadius: 25))
        }
        .buttonStyle(PressFade())
        .accessibilityIdentifier(id)
    }
}

/// A few words over as few lines as they need, the lines about the same length: never one word left alone on the last. Chinese and
/// Japanese break after a mark, not inside a phrase.
struct Balanced: View {
    let text: String, size: Double
    var body: some View {
        Even { Text(L10n.tight(Self.joined(text), size: size)).fixedSize(horizontal: false, vertical: true) }
            .accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
    private static func joined(_ s: String) -> String {
        guard L10n.lang.hasPrefix("zh") || L10n.lang.hasPrefix("ja") else { return s }
        let marks: Set<Character> = ["，", "、", "。", "：", "；", " "], cs = Array(s)
        return cs.indices.map { i in i + 1 < cs.count && !marks.contains(cs[i]) ? "\(cs[i])\u{2060}" : String(cs[i]) }.joined()
    }
    /// The narrowest width that takes no more lines than the full one.
    private struct Even: Layout {
        private func width(_ v: LayoutSubview, _ full: Double) -> Double {
            let h = v.sizeThatFits(.init(width: full, height: nil)).height
            var lo = full * 0.4, hi = full
            guard v.sizeThatFits(.init(width: .infinity, height: nil)).width > full else { return full }
            while hi - lo > 2 { let m = (lo + hi) / 2; if v.sizeThatFits(.init(width: m, height: nil)).height <= h + 0.5 { hi = m } else { lo = m } }
            return hi
        }
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let v = subviews.first else { return .zero }
            guard let w = proposal.width, w.isFinite, w > 0 else { return v.sizeThatFits(proposal) }
            return v.sizeThatFits(.init(width: width(v, w), height: nil))
        }
        func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: b.origin, proposal: .init(width: b.width + 0.5, height: b.height))
        }
    }
}

// MARK: - the cover

private struct CardCover: View {
    let close: () -> Void
    let open: () -> Void
    /// More of the poem lies below (the largest text sizes).
    @State private var more = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.highContrast) private var hc

    var body: some View {
        VStack(spacing: 0) {
            HStack { BackToBook(close: close); Spacer() }.padding(.horizontal, 8).frame(height: 48)
            GeometryReader { g in
                front(CGSize(width: min(350, g.size.width - 32), height: min(600, g.size.height - 24)))
                    .frame(width: g.size.width, height: g.size.height)
            }
        }
    }

    private func front(_ s: CGSize) -> some View {
        let big = typeSize.isAccessibilitySize, r = UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 4, bottomTrailingRadius: 14, topTrailingRadius: 14)
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(L10n.t("xmas.title")).font(FontBook.shared.songti(.bold, 38, relativeTo: .largeTitle)).foregroundStyle(Tok.ink900)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.t("xmas.sub")).font(.caption).foregroundStyle(Tok.ink700).padding(.top, 6)
                    VStack(alignment: .trailing, spacing: 6) {
                        ForEach(L10n.t("xmas.poem").split(separator: "\n").map(String.init), id: \.self) { Balanced(text: $0, size: 16) }
                    }
                    .font(FontBook.shared.songti(.regular, 16, relativeTo: .body)).foregroundStyle(hc ? .white : Color(hex: 0xDFE9FA))
                    .lineSpacing(5).padding(.top, 18)
                }
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 26).padding(.top, 30).padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicatorsFlash(onAppear: true)
            .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY > 12 } action: { _, m in more = m }
            // the words fade out where they go on, with an arrow
            .mask(VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, more ? .clear : .black], startPoint: .top, endPoint: .bottom).frame(height: 64) })
            .overlay(alignment: .bottom) {
                if more { Image(systemName: "chevron.down").font(.system(size: 22, weight: .bold)).foregroundStyle(Tok.ink900).accessibilityHidden(true).allowsHitTesting(false) }
            }
            CardButton(title: L10n.t("xmas.open"), id: "card.open", width: 112, action: open)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 24).padding(.bottom, 24).padding(.top, 8)
        }
        .frame(width: s.width, height: s.height)
        .background(alignment: .bottomLeading) {
            // the half that was drawn: the crease is the card's own spine
            Canvas { c, size in
                let u = size.height / 6.4
                c.scaleBy(x: u, y: u)
                let w = HalfTreeView.widths
                CardDraw.fill(snow: CardDraw.snow(rows: w.count) { d, r in r >= 0 && r < w.count && d >= 0 && d < w[r] }, in: c)
            }
            .frame(height: s.height * (big ? 0.2 : 0.58))
            .accessibilityElement().accessibilityLabel(L10n.t("xmas.coverLabel")).accessibilityAddTraits(.isImage)
        }
        .background { LinearGradient(colors: [.black.opacity(0.22), .clear], startPoint: .leading, endPoint: UnitPoint(x: 0.05, y: 0.5)) }
        .background(hc ? Night.hcPaper : Night.paper)
        .clipShape(r)
        .overlay(r.strokeBorder(.white.opacity(hc ? 1 : 0.07), lineWidth: hc ? 1.5 : 1))
        .shadow(color: .black.opacity(0.5), radius: 18, y: 16)
    }
}

// MARK: - a level

private struct CardLevel: View {
    @Bindable var model: GameModel
    @Binding var words: Double
    let close: () -> Void
    let settings = AppSettings.shared
    @State private var walkOpen = false
    /// Level 1's hand has something to say once the card has been looked at for a moment.
    @State private var tipReady = false

    var body: some View {
        VStack(spacing: 0) {
            top.onGeometryChange(for: Double.self) { Double($0.frame(in: .global).maxY) } action: { words = $0 }
            ZStack(alignment: .bottom) {
                // the band under the card is kept free for what is said there
                GeometryReader { g in CardBoard(model: model, available: g.size) }.padding(.bottom, 56)
                said
            }
            .frame(maxHeight: .infinity)
            .overlay(alignment: .bottomTrailing) {
                if walkOpen && !model.won { WalkPanel(model: model, open: $walkOpen).padding(12) }
            }
            controls
        }
        .task(id: model.index) {
            tipReady = false
            guard model.index == 0 else { return }
            try? await Task.sleep(for: .seconds(0.9))
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.3)) { tipReady = true } }
        }
    }

    private var line: Color { settings.contrastHigh ? .white : Color(hex: 0xD2DFF4) }
    /// The system's Songti and Mincho have no weight between regular and bold: a hair's breadth more makes the medium.
    private var thin: Bool { L10n.lang.hasPrefix("zh") || L10n.lang.hasPrefix("ja") }

    private var top: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                BackToBook(close: close)
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)   // balances the two on the right
                Spacer(minLength: 4)
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Text(model.levelText.name).font(FontBook.shared.songti(.semibold, 19, relativeTo: .headline)).foregroundStyle(Tok.ink900).layoutPriority(1)
                    Text(verbatim: "\(model.index + 1) / \(model.pack.levels.count)").font(.footnote.monospacedDigit()).foregroundStyle(Tok.ink700)
                }
                .lineLimit(1).minimumScaleFactor(0.35)   // 0.5 is enough but for Display Zoom's 320 pt
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.t("xmas.count", ["n": model.index + 1]) + L10n.t("sep") + model.levelText.name)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("level.name")
                Spacer(minLength: 4)
                icon("arrow.counterclockwise.circle", on: model.canRestart) { model.restart() }
                    .accessibilityLabel(L10n.t("restartLabel")).accessibilityHint(L10n.t("restartHint")).accessibilityIdentifier("restart")
                    .keyboardShortcut("r", modifiers: [])
                icon("questionmark.circle", on: model.hintAvailable && !model.won) { model.hint() }
                    .accessibilityLabel(L10n.t("hint")).accessibilityValue(model.hintAvailable ? "" : L10n.t("hint.soon")).accessibilityIdentifier("hint")
            }
            .padding(.horizontal, 8).frame(minHeight: 48)
            Balanced(text: model.levelText.line, size: 16).font(FontBook.shared.songti(.medium, 16, relativeTo: .subheadline))
                .foregroundStyle(line)
                .shadow(color: thin ? line : .clear, radius: 0, x: 0.35)
                .multilineTextAlignment(.center).lineSpacing(3)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)   // the board needs the room; the line is read out in full
                .padding(.horizontal, 24).padding(.bottom, DuoScreen.hingeX == nil ? 0 : 8)   // the low inner display: the card would touch it
        }
    }

    private func icon(_ symbol: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 22, weight: .regular)).foregroundStyle(Tok.ink900)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .opacity(on ? 1 : 0.3).disabled(!on)
        .animation(settings.motionReduced ? .linear(duration: 0.2) : .easeInOut(duration: 0.5), value: on)
    }

    /// One line under the card at a time: a win, what just happened, or what the hand is showing.
    @ViewBuilder private var said: some View {
        if model.caption {
            Text(L10n.t("xmas.saidWin")).font(FontBook.shared.songti(.bold, 21, relativeTo: .title3)).foregroundStyle(Tok.ink900)
                .multilineTextAlignment(.center).padding(.horizontal, 24).padding(.bottom, 12)
                .transition(.opacity).accessibilityHidden(true)
        } else if let t = model.toast {
            bubble(t, Night.bubble, Tok.ink900).transition(.opacity).accessibilityHidden(true)   // already announced
        } else if let t = tip {
            bubble(t, Night.lamp, Color(hex: 0x2B1C00)).transition(.opacity).accessibilityIdentifier("card.tip")
        }
        if settings.soundMode, let a = model.lastAnnouncement { SoundCaption(text: a).allowsHitTesting(false) }
    }
    private func bubble(_ text: String, _ fill: Color, _ ink: Color) -> some View {
        Balanced(text: text, size: 16).font(.callout).foregroundStyle(ink).multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(fill))
            .overlay { if settings.contrastHigh && fill == Night.bubble { RoundedRectangle(cornerRadius: 12).strokeBorder(.white, lineWidth: 1.5) } }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)   // clear of the card above it
            .padding(.horizontal, 20).padding(.bottom, 6)
            .allowsHitTesting(false)
    }
    private var tip: String? {
        guard tipReady, model.index == 0, !model.won, !model.dragging, model.motionTarget == nil, !model.walking else { return nil }
        if model.posture == .closed { return L10n.t("xmas.demoTap") }
        return model.angle == 0 ? L10n.t(settings.motionReduced || settings.showButtons ? "xmas.demoStill" : "xmas.demoDrag") : nil
    }

    @ViewBuilder private var controls: some View {
        let shut = (model.motionTarget ?? model.angle) >= 90
        HStack(spacing: 10) {
            if settings.showButtons {
                quiet(L10n.t("walk.tab"), id: "walk.tab", on: !model.won) { walkOpen.toggle() }
                    .accessibilityAddTraits(walkOpen ? .isSelected : [])
            }
            if model.showNext { CardButton(title: L10n.t("xmas.next"), id: "win.next") { walkOpen = false; model.go(model.index + 1) } }
            else {
                CardButton(title: L10n.t(shut ? "xmas.openCard" : "xmas.closeCard"), id: "card.fold", glow: model.foldGlow) { model.foldTo(shut ? 0 : 180) }
                    .keyboardShortcut("f", modifiers: [])
                    .disabled(model.won || model.reopening).opacity(model.won ? 0 : 1)
            }
            if settings.showButtons { quiet(L10n.t("undo"), id: "undo", on: model.canUndo && !model.won) { model.undo() } }
        }
        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 16)
    }
    private func quiet(_ title: String, id: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.callout).foregroundStyle(Tok.ink900).lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, 10).frame(minWidth: 72, minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 25).strokeBorder(settings.contrastHigh ? .white : Night.edge, lineWidth: 1.5))
                .contentShape(RoundedRectangle(cornerRadius: 25))
        }
        .buttonStyle(PressFade()).disabled(!on).opacity(on ? 1 : 0.35)
        .accessibilityIdentifier(id)
    }
}

// MARK: - the closing picture

private struct CardEnding: View {
    let ribbon: [Cell]
    let close: () -> Void
    let again: () -> Void
    @State private var drawn = 0.0
    @State private var tied = 0.0
    @State private var words = 200.0
    @AccessibilityFocusState private var focus: Bool

    var body: some View {
        GeometryReader { g in
            // at the largest text sizes the words need more than the screen: the picture keeps its size and the page scrolls
            let picture = max(min(g.size.width, 300), g.size.height - words)
            ScrollView {
                VStack(spacing: 0) {
                    HalfTreeView(ribbon: ribbon, progress: drawn, tied: tied)
                        .padding(.horizontal, 12).padding(.top, 40).padding(.bottom, 14)
                        .frame(maxWidth: 760)
                        .frame(width: g.size.width, height: picture)
                    VStack(spacing: 14) {
                        Text(L10n.tight(L10n.t("xmas.ending"), size: 22)).font(FontBook.shared.songti(.semibold, 22, relativeTo: .title2)).foregroundStyle(Tok.ink900)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader).accessibilityFocused($focus).accessibilityIdentifier("card.ending")
                        if HalfTreeView.hasWish {
                            Text(L10n.t("xmas.wish")).font(FontBook.shared.songti(.regular, 14, relativeTo: .subheadline)).tracking(0.7).foregroundStyle(Tok.ink700)
                                .multilineTextAlignment(.center).padding(.top, -6).opacity(tied).accessibilityIdentifier("card.wish")
                        }
                        CardShareButton(ribbon: ribbon)
                        Button(action: again) {
                            Text(L10n.t("xmas.again")).font(.subheadline).foregroundStyle(Tok.ink700).padding(.horizontal, 16).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PressFade()).accessibilityIdentifier("card.again")
                    }
                    .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 12)
                    .frame(width: g.size.width)
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { words = $0 }
                }
            }
            .scrollBounceBehavior(.basedOnSize).scrollClipDisabled()
        }
        .overlay(alignment: .topLeading) { BackToBook(close: close).padding(.horizontal, 8).padding(.top, 2) }
        .task {
            UIAccessibility.post(notification: .screenChanged, argument: nil)
            focus = true
            guard !AppSettings.shared.motionReduced else { drawn = 1; tied = 1; return }
            try? await Task.sleep(for: .seconds(0.5))
            withAnimation(.easeInOut(duration: 3.6)) { drawn = 1 }
            try? await Task.sleep(for: .seconds(3.6))
            withAnimation(.easeOut(duration: 0.35)) { tied = 1 }
        }
    }
}

#if DEBUG
/// UI tests (-probe YES): what was last said, and which saves exist — the book's keys apart from the card's.
private struct CardProbe: View {
    let model: GameModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let all = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
            let text = { (card: Bool) in all.filter { $0.key.hasPrefix("fold.xmas") == card }.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ";") }
            HStack(spacing: 0) {
                item("said", model.lastAnnouncement ?? ""); item("book", text(false)); item("card", text(true))
            }
        }
    }
    private func item(_ id: String, _ value: String) -> some View {
        Color.clear.frame(width: 2, height: 2).accessibilityElement().accessibilityIdentifier("card.probe.\(id)").accessibilityValue(value)
    }
}
#endif
