import SwiftUI
import FoldCore

// Vol. 5 《回信》, ch. 17 「应」 on: she answers every step you take (FoldCore `Level.isReply`; docs/plan-1.2.md §4.0). FoldGame decides
// what she does; here it becomes haptics, sound, captions and words. The rule for the words: nothing she does goes unsaid.

/// What the model remembers of her between two announcements.
struct HerNews {
    /// Her steps and waits since the last time they were said.
    var steps = 0, waits = 0
    /// What stopped her at those waits: each reason once, as it first came.
    var whys: [Rules.Block] = []
    /// What she did on a walk that was cut short, worded there and then: a fold may take her on before it is said.
    var cut: [String] = []
    /// She walked from the other page onto yours (only the shut book does that).
    var crossed = false
    /// Where a ridden shadow picked her up: the ride is said once, where it ends, as yours is.
    var rideFrom: Cell?
    /// A crane brought her to this square.
    var flewTo: Cell?
    /// A loose stone would have rolled on if she had not stood in its way (ch. 18).
    var braked = false
    /// Which page each of you was on once the book had shut (and its cranes had flown), true for the folding one, and whether she has been
    /// said to be on your page since; and, once it is open again, what that came to.
    var sidesAtShut: SidesAtShut?
    var sides: Sides?
    enum Sides { case swapped, together }
    struct SidesAtShut { var you: Bool, her: Bool, hereSaid = false }
}

/// How she is drawn between events (§4.0): she sets out 80 ms after you, and a wait shows for `herWaitPose`.
struct HerPose: Equatable {
    /// The way she faces on screen; standing still she looks left, to your bank.
    var right = false
    /// Steps taken on this entry: what her walk's animation listens to, so that an undo or a death moves her at once.
    var steps = 0
    /// Her walking frame, 0 when she stands.
    var frame = 0
    var waiting = false
    /// When a loose stone stopped in front of her: her lamp swings from then on, for `joltFor`.
    var joltAt: Date?
    static let joltFor = 0.9
    /// Degrees her lamp is off its rest, `t` seconds after the stone stopped.
    static func swing(_ t: Double) -> Double { t < 0 || t >= joltFor ? 0 : 26 * exp(-3.6 * t) * sin(2 * .pi * 2.6 * t) }
}

extension GameModel {
    /// How long her answer trails your step (§4.0: a real frame is too short to see).
    static let herDelay = 0.08
    /// How long a wait stays in her pose; her next step ends it sooner, so a quick walk is not held up.
    static let herWaitPose = 0.8
    /// Walks on which the screen says why she waits, on each entry to a level (the first wait of each); after that her pose says it. VoiceOver hears every one.
    static let herWaitCaptions = 2

    // MARK: events

    func herStepped(from: Cell, to: Cell) {
        herNews.steps += 1
        herTurns(from: from, toward: to)
        herPose.steps += 1; herPose.waiting = false
        if !settings.motionReduced { herPose.frame = herPose.frame == 1 ? 0 : 1 }
        herPoseEnds(after: Self.herDelay + 0.24)
        let right = rules.isRight(to.c)
        if right != herOnRight { herOnRight = right; herNews.crossed = right == rules.isRight(char.c) }
        if settings.soundMode { sound.note(row: to.r, timbre: .bell, pan: pan(of: to), volume: 0.35, delay: Self.herDelay) }
    }

    func herWaited(_ why: Rules.Block, from: Cell, facing: Cell) {
        herTurns(from: from, toward: facing)
        herPose.waiting = true; herPose.frame = 0
        herPoseEnds(after: Self.herWaitPose)
        herNews.waits += 1
        if !herNews.whys.contains(why) { herNews.whys.append(why) }
        guard !herWaitedOnWalk else { return }
        herWaitedOnWalk = true; herWaitCount += 1
        guard herWaitCount <= Self.herWaitCaptions else { return }
        show(L10n.cap(Self.herWaitText(why)), speak: false)   // said by `herWords`, with where you got to
    }

    /// She turns to the side she walks to or is stopped at; `to` may lie off the board. Up and down the screen she keeps the way she faced.
    func herTurns(from: Cell, toward to: Cell) {
        func x(_ c: Cell) -> Int {
            if orientation == .horizontalCrease { return c.r }
            // past 90° the folding page is seen from behind, over the other
            return angle > 90 && c.c >= config.columnsPerPage ? rules.mirror(c.c) : c.c
        }
        if x(to) != x(from) { herPose.right = x(to) > x(from) }
    }

    /// Back to standing; under Reduce Motion a wait keeps its pose until she next moves.
    private func herPoseEnds(after seconds: Double) {
        herPoseTask?.cancel()
        herPoseTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            self.herPose.frame = 0
            if !self.settings.motionReduced { self.herPose.waiting = false }
        }
    }

    func herSlid(from: Cell, to: Cell) {
        if herNews.rideFrom == nil { herNews.rideFrom = from }
        haptics.tick()
        sound.note(row: to.r, timbre: .bell, pan: pan(of: to), volume: 0.35)
    }

    func herFlew(to: Cell) {
        herNews.flewTo = to
        herOnRight = rules.isRight(to.c)   // felt with the crane's own take-off and landing (noteCrane)
    }

    /// 「她等着：石头挡住了」: with the reason your own refused step gives.
    static func herWaitText(_ why: Rules.Block) -> String { herWaitText(1, [why]) }
    /// 「她等了2次：石头挡住了；到书边了」 for the waits of one walk.
    static func herWaitText(_ n: Int, _ whys: [Rules.Block]) -> String {
        let why = whys.map { L10n.t("no.\($0.rawValue)") }.joined(separator: L10n.t("her.whysep"))   // a reason may hold a comma of its own (no.card)
        return n == 1 ? L10n.t("her.waits", ["why": why]) : L10n.t("her.waited", ["n": n, "why": why])
    }

    /// Why she is lost, in words.
    static func herFellKey(_ cause: Rules.HerCause) -> String {
        switch cause {
        case .stone: "herCrushed"
        case .glue: "herGlue"
        case .melt: "herMelted"
        case .off: "herOff"
        case .fell: "herFell"
        }
    }

    /// A new level, a restart, an undo: nothing of hers is left to say or to play.
    func clearHer(back: Bool = false) {
        clearWax(back: back)   // ch. 19
        herNews = HerNews()
        herPoseTask?.cancel(); herPoseTask = nil
        herLampLit = true; herPose = HerPose()
        herOnRight = her.map { rules.isRight($0.c) } ?? false
    }

    /// Either of you is lost: what she did before it no longer matters, and her lamp is out until the level lies as it began (`clearHer`).
    func herSentHome() {
        guard her != nil else { return }
        herNews = HerNews()
        withAnimation(.easeOut(duration: 0.08)) { herLampLit = false }
    }

    // MARK: words

    /// A square as VoiceOver names it. Where she answers, a shut book is told by its stacks, as the squares' own labels are: two people in
    /// one stack must not be heard at two different columns.
    func spot(_ c: Cell) -> String { pos(level.isReply && posture == .closed ? Cell(rules.proj(c.c), c.r) : c) }

    /// 「她在第 2 行第 7 列，上页（右岸）」: the square and the page, never how far (§4.0). nil where there is no her.
    var herAt: String? {
        her.map { L10n.t("her.at", ["pos": spot($0), "page": pageWord($0)]) }
    }

    /// The square the 「她」 rotor goes to: where she stands now, not where she began; shut, her stack. nil where there is no her, and
    /// where the shut book has thrown her off on the third page: that lies in no stack.
    var herRotorCell: Cell? {
        guard level.isReply, let her else { return nil }
        guard posture == .closed else { return her }
        return rules.isThird(her, board) ? nil : Cell(rules.proj(her.c), her.r)
    }

    /// Her square, where VoiceOver finds none of its page's: the page leans and is not walked on, or lies aside while the third page is
    /// folded. It is then read by itself, or the rotor would have nowhere to go. `shown` is the angle drawn; side-on (landscape, the Duo)
    /// a page seen from behind has its squares only where it is walked on. What is read when: ProjectedTargets, and side-on
    /// FrontFace, TrifoldPage and SideLeanTargets.
    func herSquareAlone(shown: Double, sideOn: Bool) -> Cell? {
        guard let h = herRotorCell, !(0..<config.columnsPerPage).contains(h.c) else { return nil }
        guard rules.isRight(h.c) else { return h }   // the left page, aside
        let walked = liftedPageWalked && rules.lit(angle)
        let read = sideOn && shown > 90 ? shown < 160 && liftedPageWalked && liftedColumns.contains(h.c)
            : shown < 20 || posture == .standing || walked && !(sideOn && rules.isThird(h, board))
        return read ? nil : h
    }

    /// What she did on the steps since this was last asked, for the end of your walk: every wait, and where it left her.
    func herWalkWords() -> [String] {
        var out = herNews.cut
        herNews.cut = []
        guard let her, herNews.steps + herNews.waits > 0 else { return out }
        if herNews.waits > 0 { out.append(Self.herWaitText(herNews.waits, herNews.whys)) }
        if herNews.steps > 0 { out.append(L10n.t("her.stepped", ["pos": spot(her)])) }
        let here = rules.isRight(her.c) == rules.isRight(char.c)
        if herNews.crossed && here { out.append(L10n.t("herHere")) }
        if let said = herNews.sidesAtShut?.hereSaid {
            let still = here && (said || herNews.crossed)   // read first: an access to `herNews` inside one to `herNews` is a trap
            herNews.sidesAtShut?.hereSaid = still
        }
        herNews.steps = 0; herNews.waits = 0; herNews.whys = []; herNews.crossed = false
        return out
    }

    func herWalkCut() { herNews.cut = herWalkWords() }

    /// What the hinge did to her, for the fold's announcement: a ridden shadow, a crane.
    func herFoldWords() -> [String] {
        defer { herNews.rideFrom = nil; herNews.flewTo = nil; herNews.braked = false; herNews.sides = nil }
        guard let her else { return [] }
        var out: [String] = []
        if let from = herNews.rideFrom, from.c != her.c { out.append(L10n.t("herRode", ["col": mapCol(her.c, her.r) + 1])) }
        // the crane crosses the crease: to your page, or away from it (18-3 begins with the two of you on one page)
        if let to = herNews.flewTo { out.append(L10n.t(rules.isRight(to.c) == rules.isRight(char.c) ? "herFlew" : "herFlewAway")) }
        if herNews.braked { out.append(L10n.t("herBrake")) }
        switch herNews.sides {
        case .swapped: out.append(L10n.t("herSwapped"))
        case .together:
            if herNews.sidesAtShut?.hereSaid != true { out.append(L10n.t("herHere")) }
            herNews.sidesAtShut?.hereSaid = true
        case nil: break
        }
        return out
    }

    // MARK: the meeting (§4.0)

    /// The book is not shut or opened for the meeting, and no 「通」 falls: they stand side by side where they met, her lamp flares for
    /// 300 ms, and 「信，送到了。」 fades in. A page still turning first gets to where it was going, a finger on it lets go first.
    func startReplyAha() {
        let rm = settings.motionReduced
        ahaTask = Task { [weak self] in
            while let self, self.motionTarget != nil || self.dragging {
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled { return }
            }
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: rm ? 0.2 : 0.15)) { self.herLampFlare = true }
            self.haptics.connect()
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: rm ? 0.2 : 0.3)) { self.herLampFlare = false }
            withAnimation(.easeInOut(duration: rm ? 0.2 : 0.8)) { self.caption = true }
            try? await Task.sleep(for: .milliseconds(rm ? 200 : 800))
            if Task.isCancelled { return }
            self.haptics.success()
            if self.settings.soundMode { self.sound.chord() }
            self.finishAha()
        }
    }
}

/// VoiceOver's 「她」 rotor, on the levels where she walks; the others do not offer it.
struct HerRotor: ViewModifier {
    let model: GameModel
    let space: Namespace.ID
    func body(content: Content) -> some View {
        if model.level.isReply {
            content.accessibilityRotor(Text(L10n.t("rotor.her"))) {
                if let h = model.herRotorCell { AccessibilityRotorEntry(Text(model.label(h.c, h.r)), id: h, in: space) }
            }
        } else { content }
    }
}
