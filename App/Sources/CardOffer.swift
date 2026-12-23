import SwiftUI
import FoldCore

// 1.1.2 (docs/xmas-1.1.1.md 「1.1.2」): in season, once a year, the blue card comes out of the cover's fold by itself: it slides out, flies to
// the middle of the screen as night falls, the greeting and the poem appear under it, and the card opens. 「先不玩」 tucks it back.

extension SeasonalCard {
    static var season: Int? { seasonYear(today, calendar: .current) }
    static var afterChristmas: Bool { isAfterChristmas(today, calendar: .current) }
}

/// This launch: the first opening of a new install or not. Read once, before anything is saved (LetterfoldApp's model).
enum Opening {
    static let isFirst: Bool = {
        let d = UserDefaults.standard, id = Bundle.main.bundleIdentifier ?? "", fm = FileManager.default
        #if DEBUG
        // -newInstall YES (UI tests): wiped, as just installed; NO: an update, whatever is there
        if d.bool(forKey: "newInstall") { d.removePersistentDomain(forName: id) } else if d.object(forKey: "newInstall") != nil { return false }
        #endif
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first
        let first = FirstOpening.isFirst(stored: d.persistentDomain(forName: id) ?? [:],
                                         hasFiles: docs.flatMap { try? fm.contentsOfDirectory(atPath: $0.path) }?.isEmpty == false)
        if first { d.set(true, forKey: FirstOpening.key) }
        return first
    }()
    /// The cover is on the screen: from the next launch on, this is no longer a new install.
    static func seen() { if isFirst { UserDefaults.standard.set(false, forKey: FirstOpening.key) } }
}

/// The offer's clock and what is on the screen. One per cover.
@Observable
final class CardOffer {
    /// It leads straight into the first level. false: to the card's own cover first.
    static let opensOnLevel = true

    /// off; out: the card slides out of the fold, still printed on the page; up: it flies and the words come; still: everything is there;
    /// back: it returns to the fold; gone: the card is opening.
    enum Stage { case off, out, up, still, back, gone }
    private(set) var stage = Stage.off
    /// The card is drawn by the overlay, not by the page.
    private(set) var lifted = false
    /// The page draws no card then. (Reduce Motion: the page keeps its own, the night fades in over it.)
    var offPage: Bool { lifted && !fades }
    /// No flight: the whole picture fades in at once. Reduce Motion; and a screen reader, which would have nothing to read meanwhile.
    private(set) var fades = false
    // 0 … 1
    private(set) var flight = 0.0
    private(set) var night = 0.0
    /// The greeting, its second line, 「先不玩」, the poem's three lines.
    private(set) var greeting = 0.0
    private(set) var second = 0.0
    private(set) var later = 0.0
    private(set) var lines = [0.0, 0.0, 0.0]
    /// The whole picture (Reduce Motion fades it in as one).
    private(set) var all = 1.0
    /// 「先不玩」 and the card answer: from the greeting on, and not to the tap that skipped to it.
    private(set) var answers = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored var model: GameModel?
    @ObservationIgnored var router: Router?
    /// The page's own card: how far it is out of the fold.
    @ObservationIgnored var slide: (Double) -> Void = { _ in }

    var on: Bool { stage != .off }
    private var rm: Bool { AppSettings.shared.motionReduced }
    /// Nobody is carried off while a screen reader or a switch is reading.
    private var waits: Bool { !AppSettings.shared.voiceOver && !AppSettings.shared.switchControl }

    /// DEBUG: -offerPace <n>: everything takes n times as long (UI tests that act in the middle of it).
    static let pace: Double = {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "offerPace"); return v > 0 ? v : 1
        #else
        return 1
        #endif
    }()
    private func pause(_ s: Double) async throws { try await Task.sleep(for: .seconds(s * Self.pace)) }
    private func run(_ body: @escaping @MainActor () async throws -> Void) {
        task?.cancel()
        task = Task { @MainActor in try? await body() }
    }
    private func quietly(_ change: () -> Void) {
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t, change)
    }

    /// From the cover at rest.
    func start() {
        guard stage == .off else { return }
        all = 1; fades = rm || !waits
        run { [self] in
            if fades {
                quietly { stage = .up; lifted = true; flight = 1; night = 1; greeting = 1; second = 1; later = 1; lines = [1, 1, 1]; all = 0 }
                try await pause(0.03)
                router?.night(true)
                withAnimation(.linear(duration: 0.3 * Self.pace)) { all = 1 }
                try await pause(0.3)
                settle()
                return
            }
            stage = .out
            model?.haptics.soft(); model?.sound.rub(volume: 0.25)
            withAnimation(.spring(response: 0.45 * Self.pace, dampingFraction: 0.8)) { slide(1) }
            try await pause(0.45)
            // the same card in the same place, in one frame; only then does it leave the page
            quietly { stage = .up; lifted = true }
            try await pause(0.02)
            withAnimation(.easeInOut(duration: 0.7 * Self.pace)) { flight = 1 }
            withAnimation(.easeIn(duration: 0.55 * Self.pace)) { night = 1 }
            try await pause(0.68)
            router?.night(true)   // the status bar turns once nothing moves: it costs a frame or two
            model?.sound.note(row: 3, timbre: .bell, pan: 0, volume: 0.4)
            withAnimation(.easeOut(duration: 0.45 * Self.pace)) { greeting = 1 }
            withAnimation(.easeOut(duration: 0.45 * Self.pace).delay(0.15 * Self.pace)) { second = 1 }
            withAnimation(.easeOut(duration: 0.3 * Self.pace).delay(0.3 * Self.pace)) { later = 1 }
            try await pause(0.6)
            seen(); answers = true
            for i in 0..<3 {
                try await pause(i == 0 ? 0.2 : 0.5)
                withAnimation(.easeOut(duration: 0.4 * Self.pace)) { lines[i] = 1 }
            }
            try await pause(0.4)
            settle()
        }
    }

    private func seen() { CardProgress.shared.markOffered(SeasonalCard.season) }

    /// Everything is on the screen: it stays as long as it takes to read, then opens.
    private func settle() {
        seen()
        stage = .still; answers = true
        wait()
    }
    private func wait() {
        guard waits else { task?.cancel(); return }
        run { [self] in try await pause(rm ? 4.5 : 3); if waits { open() } }
    }

    /// A tap before the greeting is there: straight to the still picture. It never opens the card, and never puts it away.
    func skip() {
        guard stage == .out || stage == .up, !answers else { return }
        run { [self] in
            seen()
            if !lifted { quietly { slide(1); stage = .up; lifted = true }; try await pause(0.02) }
            router?.night(true)
            withAnimation(.easeOut(duration: 0.15 * Self.pace)) { flight = 1; night = 1; greeting = 1; second = 1; later = 1; lines = [1, 1, 1]; all = 1 }
            try await pause(0.35)   // a double tap is still the same tap
            settle()
        }
    }

    /// The card or the words were tapped, or the time is up.
    func open() {
        guard answers, stage == .up || stage == .still else { return }
        task?.cancel()
        stage = .gone; answers = false
        router?.openCard(onLevel: Self.opensOnLevel)
    }

    /// 「先不玩」: back into the fold.
    func putBack() {
        guard answers, stage == .up || stage == .still else { return }
        stage = .back; answers = false
        run { [self] in
            if fades {
                withAnimation(.linear(duration: 0.2 * Self.pace)) { all = 0 }
                try await pause(0.1); router?.night(false); try await pause(0.1)
                reset()
                return
            }
            withAnimation(.easeOut(duration: 0.2 * Self.pace)) { greeting = 0; second = 0; later = 0; lines = [0, 0, 0] }
            withAnimation(.easeInOut(duration: 0.5 * Self.pace)) { flight = 0; night = 0 }
            try await pause(0.52)
            quietly { lifted = false }
            router?.night(false)
            try await pause(0.02)
            withAnimation(.spring(response: 0.4 * Self.pace, dampingFraction: 0.82)) { slide(0) }
            try await pause(0.36)
            model?.haptics.soft()
            quietly { stage = .off }
        }
    }

    /// Put away at once, without a movement.
    func reset() {
        task?.cancel(); task = nil
        guard stage != .off else { return }
        router?.night(false)
        quietly {
            slide(0); lifted = false; flight = 0; night = 0; greeting = 0; second = 0; later = 0; lines = [0, 0, 0]; all = 1
            answers = false; stage = .off
        }
    }

    /// The app left the screen. Before the greeting was all there nothing was shown: it starts over next time. After it, the picture waits.
    func leave() {
        switch stage {
        case .off, .gone: break
        case .out, .up where !answers, .back: reset()
        case .up, .still:
            task?.cancel()
            quietly { flight = 1; night = 1; later = 1; greeting = 1; second = 1; lines = [1, 1, 1]; stage = .still }
        }
    }
    func comeBack() { if stage == .still { wait() } }

    /// The window changed size under it (a Duo opened).
    func resized() { if stage == .back { reset() } else { skip() } }
}

/// The offer over the whole cover.
struct CardOfferView: View {
    let offer: CardOffer
    @AccessibilityFocusState private var focus: Bool
    @Environment(\.highContrast) private var hc
    @Environment(\.dynamicTypeSize) private var typeSize
    private let fonts = FontBook.shared

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, top = g.safeAreaInsets.top
            // the page's card when it is all the way out (TuckedCard at 1; its y counts from the top edge of the screen)
            let pocket = CardPocket(w: w, foldL: h * 0.40, foldR: h * 0.47)
            let from = CGPoint(x: pocket.x, y: pocket.foldY - CardPocket.peek - 46 + CardPocket.size.height / 2 - top)
            ZStack {
                // a tap anywhere skips to the still picture; afterwards it does nothing
                Color.clear.contentShape(Rectangle()).ignoresSafeArea().onTapGesture { offer.skip() }.accessibilityHidden(true)
                if offer.lifted {
                    Night.table.ignoresSafeArea().opacity(offer.night).allowsHitTesting(false).accessibilityHidden(true)
                    if !hc { Flakes().opacity(offer.night) }
                    column(h + top + g.safeAreaInsets.bottom, from: from).frame(width: w, height: h)
                }
            }
            .frame(width: w, height: h)
            .coordinateSpace(.named("offer"))
            .onChange(of: g.size) { offer.resized() }
        }
        .opacity(offer.all)
        #if DEBUG
        // UI tests (-probe YES): their tree also lists what is hidden from a screen reader
        .overlay(alignment: .topLeading) {
            if UserDefaults.standard.bool(forKey: "probe") {
                Color.clear.frame(width: 2, height: 2).accessibilityElement().accessibilityIdentifier("offer.probe").accessibilityValue(offer.answers ? "answers" : "coming")
            }
        }
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { offer.putBack() }
        .onChange(of: offer.stage) { _, s in
            guard s == .still else { return }
            UIAccessibility.post(notification: .screenChanged, argument: nil)
            focus = true
        }
    }

    private func column(_ screen: Double, from: CGPoint) -> some View {
        let height = min(235, max(typeSize.isAccessibilitySize ? 110 : 141, screen * 0.30))
        return VStack(spacing: 0) {
            Spacer(minLength: 16)
            card(height, from: from)
            ViewThatFits(in: .vertical) { words(poem: true); words(poem: false) }
                .padding(.top, 24)
                .layoutPriority(1)
                .contentShape(Rectangle())
                .onTapGesture { if offer.answers { offer.open() } else { offer.skip() } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(greeting + "\n" + L10n.t("xmas.poem"))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("offer.words")
                .accessibilityFocused($focus)
                .accessibilityHidden(!offer.answers)
                .accessibilitySortPriority(3)
            Spacer(minLength: 16)
            later.padding(.bottom, 12).layoutPriority(2)
        }
        .frame(maxWidth: 420)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }

    private func card(_ height: Double, from: CGPoint) -> some View {
        let small = CardPocket.size, k = height / small.height, f = offer.flight
        return CardFace(scale: k)
            .frame(width: small.width * k, height: height)
            .compositingGroup()
            .shadow(color: .black.opacity(0.22), radius: 5 * k, y: 3 * k)
            // laid out where it ends; the flight is a way back to the fold, so a new layout never leaves it astray
            .visualEffect { c, p in
                let r = p.frame(in: .named("offer"))
                return c.scaleEffect(1 / k + (1 - 1 / k) * f).offset(x: (from.x - r.midX) * (1 - f), y: (from.y - r.midY) * (1 - f))
            }
            .contentShape(Rectangle())
            .onTapGesture { if offer.answers { offer.open() } else { offer.skip() } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.t("xmas.app.label")).accessibilityValue(L10n.t("xmas.app.free"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { offer.open() }
            .accessibilityIdentifier("offer.card")
            .accessibilityHidden(!offer.answers)
            .accessibilitySortPriority(2)
    }

    private var greeting: String { L10n.t(SeasonalCard.afterChristmas ? "xmas.app.wishLate" : "xmas.wish") }

    private func words(poem: Bool) -> some View {
        VStack(spacing: 0) {
            Text(greeting).font(fonts.songti(.bold, 30, relativeTo: .title)).foregroundStyle(hc ? .white : CardInk.text)
                .lineLimit(2).minimumScaleFactor(0.6)
                // the empty half of a last 「。」 would push the words left of the line under them
                .offset(x: L10n.lang.hasPrefix("zh") || L10n.lang.hasPrefix("ja") ? 6 : 0)
                .opacity(offer.greeting).offset(y: 6 * (1 - offer.greeting))
            if L10n.lang.hasPrefix("zh") {
                Text(verbatim: SeasonalCard.afterChristmas ? "Happy Holidays" : "Merry Christmas")
                    .font(.system(.title3, design: .serif).italic()).foregroundStyle(hc ? .white : CardInk.text2)
                    .padding(.top, 4)
                    .opacity(offer.second).offset(y: 6 * (1 - offer.second))
            }
            if poem {
                VStack(spacing: 6) {
                    ForEach(Array(L10n.t("xmas.poem").split(separator: "\n").map(String.init).enumerated()), id: \.offset) { i, line in
                        let v = i < 3 ? offer.lines[i] : 1
                        Balanced(text: line, size: 16).opacity(v).offset(y: 4 * (1 - v))
                    }
                }
                .font(fonts.songti(.regular, 16, relativeTo: .body)).foregroundStyle(hc ? .white : Color(hex: 0xDFE9FA)).lineSpacing(5)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.top, 18)
            }
        }
        .multilineTextAlignment(.center)
        .dynamicTypeSize(...(typeSize.isAccessibilitySize ? DynamicTypeSize.accessibility1 : .accessibility3))
        .frame(maxWidth: .infinity)
    }

    /// 「先不玩」, underlined like the map's 「物件笺」.
    private var later: some View {
        Button { offer.putBack() } label: {
            Text(L10n.t("xmas.app.later")).font(.subheadline).foregroundStyle(hc ? .white : CardInk.text2)
                .multilineTextAlignment(.center)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) {
                    HLine().stroke(hc ? .white : CardInk.text2, style: StrokeStyle(lineWidth: 1, dash: hc ? [] : [1.5, 2.5])).frame(height: 1)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .opacity(offer.later)
        .allowsHitTesting(offer.answers)
        .accessibilityIdentifier("offer.later")
        .accessibilityHidden(!offer.answers)
        .accessibilitySortPriority(1)
    }
}
