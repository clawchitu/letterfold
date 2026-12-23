import Foundation

/// Something the UI should react to (sound, haptics, VoiceOver).
public enum GameEvent: Sendable, Equatable {
    case postureChanged(from: Posture, to: Posture)
    case stamped(Rules.Stamp)
    /// New cells became reachable after the hinge moved.
    case connected
    /// The goal became reachable after the hinge moved (playtest 10/20: "a path connects" is only said for this;
    /// new squares that do not reach the goal are `connected` alone).
    case goalInReach
    /// Some cells stopped being reachable.
    case lost
    case shadeChanged
    case slid(to: Cell)
    case fell(crushed: Bool)
    case stepped(to: Cell)
    case blocked
    case won
    /// The goal can no longer be reached from here without undo or restart (vol. 2 dead ends, design-review-v2c1 §3):
    /// checked as the book shuts and as it opens again; sent once, on the move that made it so.
    case deadEnd
    /// The closed book was turned over (vol. 2 ch. 6 「翻」): `face` 1 = the third page now faces the left page.
    case flipped(face: Int)
    /// The turn brought a stone down on the figure (its cause; logic.js flip `crush`): the level starts again — grids
    /// and face as they began, the figure on the start, the book still shut (logic.js restart). Sent after `.flipped`
    /// (which carries the face the turn came to); a crushing turn presses nothing, so no `.stamped`.
    case flipCrushed(Rules.CrushCause)
    /// The lifted page passed upright (vol. 3 ch. 9 「滚」): these loose stones rolled one cell towards the crease, nearest
    /// the crease first (logic.js roll events). Sent before the shadows of the same sub-step are read.
    case rolled([Rules.Roll])
    /// The crane the figure stood on flew at the press (vol. 3 ch. 10 「鹤」, logic.js `carried`): she is on its landing, on
    /// the other page (closed, the same stack — the open book shows it). Sent after the press's `.stamped` events.
    case carried(to: Cell)
    /// Vol. 3 ch. 12 「三折」: the other crease was taken (`face` 2 = the third page's own crease; 0 / 3 = the book's, the
    /// third page flat / folded onto the right page). The figure and the trail are re-read in the new view.
    case creased(face: Int)
    /// Vol. 3 ch. 12: the third page will not fold down — it stopped short at foldMin − 5 (logic.js flapBlock, main.js
    /// setAngle: a refused fold with a toast, never a death). Sent once per setAngle that hit it.
    case flapRefused(Rules.FlapBlock)
    /// Vol. 3 ch. 12: the book closed with the third page lying open and the figure on it (logic.js offBook, crushCause
    /// 'off'). Sent just before its `.fell`.
    case offBook
    /// The level starts again laid out flat after a death: a trifold (vol. 3 ch. 12, main.js fall: F.restart, angle 0), and every level where
    /// she answers (vol. 5), whichever of you died — grids as they began, face 0, both of you at the start, the book flat. Sent right
    /// after `.fell`, `.herFell` or `.flipCrushed`; the hinge motion that caused it is over, nothing is pressed. On a level with her it is the last
    /// event: the ways of the new board are not news. (Ch. 12 may still send `.connected` or `.lost` after it, as it always has.)
    case laidFlat
    /// Vol. 4 ch. 13 「冰」: the page came to rest in the lamp window and these ice squares (visible cells) melted into water.
    case melted([Cell])
    /// Vol. 4 ch. 13: the ice under the figure melted (logic.js meltCause 'melt'). Sent after `.melted`, just before its
    /// `.fell(crushed: false)`; the book stays where it is.
    case drowned
    /// Vol. 4 ch. 13: the page came to rest flat and the water froze back into ice (grid cells).
    case froze([Cell])
    // Vol. 5 ch. 17 「应」: what she does. Each comes right after your own event of the same kind, if there is one.
    /// She answered your step: the mirror of it, or shut the same step along the stacks. Follows `.stepped`.
    case herStepped(to: Cell)
    /// Her way is blocked, she stays where she is: the square she faced and what it is (Rules.echoBlock). At an `.edge` the
    /// square is off the board, except shut at the crease: there it is a real one, on the other page.
    /// Follows `.stepped`.
    case herWaited(facing: Cell, why: Rules.Block)
    /// Vol. 5 ch. 19 「封」: your step onto the wax is refused, because she would have entered it in the same beat. Nobody moved: `yours` and `hers` are
    /// the two halves you were each stepping onto. Comes alone, in place of `.blocked`; a walk ends with it, after the steps it did take.
    case refusedTogether(yours: Cell, hers: Cell)
    /// You met her, and how. Just before `.won`, on every level where she answers.
    case met(Rules.Meeting)
    /// The shadow she stands on carried her (`.slid`).
    case herSlid(to: Cell)
    /// The crane she stood on flew with her (`.carried`).
    case herCarried(to: Cell)
    /// She fell, was crushed or drowned: the level starts again, as after your own `.fell` on a level with her (`.laidFlat` follows). A death
    /// is one of the two events, never both: yours is judged first. It ends the move, so a gesture sends at most one.
    /// `at`: the square she stood on, in the view of that moment; the board is already the new one when you hear of it.
    case herFell(Rules.HerCause, at: Cell)
}

/// A level being played: the stateful half of main.js (angle, riding shadows, stamping, undo).
public final class FoldGame {
    public let level: Level
    public let rules: Rules
    public private(set) var board: Board
    public private(set) var char: Cell
    public private(set) var angle: Double = 0
    public private(set) var posture: Posture = .open
    public private(set) var shade: [Cell: Int] = [:]
    public private(set) var won = false
    /// The book has been shut at least once: keys, ink and glue have acted (the solver's `st`).
    public private(set) var closedOnce = false
    /// The goal is out of reach for good (a dead end); undo or restart.
    public private(set) var stuck = false
    /// The cells walked so far, in order, starting at the start cell: the vermilion thread (design-spec §0.3).
    /// A fall starts it again; undo restores it.
    public private(set) var trail: [Cell]
    /// The trail index the book was last shut at (0: never shut since the thread began): steps from here on are the
    /// live thread, earlier ones the faded old stitches (thread-aging spec). A fall or a restart starts it again.
    public private(set) var lastCloseStep = 0
    /// Whose shadow carries the figure (`Rules.shadows` values), remembered from sub-step to sub-step and from move to move.
    private(set) var rideSrc: Int?
    /// The same for her.
    private(set) var herRideSrc: Int?
    /// The Christmas card's three differences from the book (the web card's main.js `press`), off everywhere else: a stone
    /// over the figure presses nothing, one close is one press until the card has opened to 90° again, and walking back
    /// over the thread winds it in.
    public var cardRules = false
    /// `cardRules`: this close has pressed (or crushed) already.
    private var pressed = false

    private struct Snapshot {
        var board: Board; var char: Cell; var angle: Double; var trail: [Cell]; var closedOnce: Bool; var stuck: Bool
        var lastCloseStep = 0
        var pressed = false
        var rested = true
        /// Whose shadow she rode: undo is not a step, and must not pick the stone again (N1).
        var rideSrc: Int? = nil
        var herRideSrc: Int? = nil
        /// Only on the snapshot of a restart, or of a move that ended in one (a death where she answers): the 折数 and resting angle before
        /// it, which undoing it brings back (Codex review 18 #2).
        var tally: FoldTally? = nil
        /// Taken while the page was still turning: the angle it was on its way to.
        var goingTo: Double? = nil
        /// The page stood where no fold had brought it to rest (caught on its way), and none was counted for it yet: the angle it last rested at.
        /// nil: this position is paid for.
        var owedFrom: Double? = nil
        /// The stop it had set out from then.
        var stop: FoldTally.Stop? = nil
    }
    private var undoStack: [Snapshot] = []
    public var canUndo: Bool { !undoStack.isEmpty }
    /// After `undo()` or `takeBack()`: the position given back is one the page was only passing through, on its way to this angle.
    /// The app turns it the rest of the way, so no undo leaves a page at an angle nobody chose. nil: it was at rest.
    public private(set) var goingTo: Double?
    /// 折数 so far (the app notes rests and turns). A restart, and a death where she answers, zeroes it and undoing that restores it (count and
    /// resting angle); other undos leave it (a fold that was made and taken back was still made).
    public var tally = FoldTally()
    /// The angle given back by an undo, if its fold is in the count: other undos leave `tally.restAngle` where the undone move had it.
    private var paidAngle: Double?
    /// The page is somewhere no fold in the count brought it: on its way, or caught there and left (`FoldTally.stop`).
    private var owesFold: Bool { paidAngle != angle && (tally.stop != nil || FoldTally.cost(from: tally.restAngle, to: angle) > 0) }
    /// A place where something was done is a rest, noted or not: a step, ice melting, the other crease, the book turned over.
    private func payFold() {
        guard owesFold else { return }
        tally.rest(at: angle)
        // the saves made since it stopped here are of the same stop: taken back, it is not paid twice
        for i in undoStack.indices.reversed() {
            guard undoStack[i].owedFrom != nil, undoStack[i].angle == angle, undoStack[i].board.face == board.face else { break }
            undoStack[i].owedFrom = nil
        }
    }
    /// The page has rested at the angle it is at, and what that melts or freezes is done (`restDue`).
    private var rested = true
    /// A trifold death laid the book flat inside the current setAngle (the sweep stops there).
    private var laidFlatNow = false
    /// The level she answers on began again in this move: nothing more is said about it.
    private var startedOver: Bool { laidFlatNow && level.isReply }

    /// The hinge is simulated in steps of at most this many degrees, so riding a shadow does not depend on frame rate.
    public static let subStep = 5.0

    public init(level: Level, config: FoldConfig = .standard) throws {
        self.level = level
        rules = Rules(config)
        board = try Board(level: level, columnsPerPage: config.columnsPerPage)
        char = board.start
        trail = [board.start]
    }

    public var config: FoldConfig { rules.config }
    public var neighbours: [Cell] { walkBlock == nil ? rules.neighbours(board, char, posture, shade) : [] }
    /// Why nobody walks in the third page's own view (ch. 12; fold-proto engine.js walkBlock): `folded` it lies on the right page, `aside`
    /// you are on the left page, which lies outside this view.
    public enum WalkBlock: String, Sendable { case folded, aside }
    /// Read it before `neighbours`, `path` and the steps: where it says something they offer nothing.
    public var walkBlock: WalkBlock? { !onFlap ? nil : posture == .closed ? .folded : char.c < 0 ? .aside : nil }
    public var reachable: Set<Cell> { rules.reachable(board, from: char, posture, shade) }
    /// Where she is on a level where she answers your steps (vol. 5), else nil.
    public var her: Cell? { board.her }
    /// The square to reach. None where she answers: she moves as you do, and `G` is only where she started.
    public var goal: Cell? { board.her == nil ? board.first(.goal) : nil }
    /// Where the goal is on any page (face nil = the left page; 1 = on the third page, at that visible cell once turned).
    public var goalAnywhere: (cell: Cell, face: Int?)? { board.her == nil ? board.locate(.goal) : nil }
    /// Which face of the right leaf faces the left page (0 right page, 1 third page).
    public var face: Int { board.face }
    /// Why 「翻」 is refused right now, or nil when the book can be turned over.
    public var flipBlock: Rules.FlipBlock? { rules.flipBlock(board, char, angle) }
    public func path(to target: Cell, exact: Bool = false) -> [Cell]? { walkBlock == nil ? rules.findPath(board, from: char, to: target, posture, shade, exact: exact) : nil }
    /// The goal can be walked to from here, now (without moving the hinge). Never while the third page lies folded in its own view:
    /// nobody walks there, and lying over the letter is not being with her (`Rules.isWin`).
    public var goalInReach: Bool { goal.map { path(to: $0) != nil } ?? false }

    // MARK: hinge

    /// Move the hinge to `target` degrees (clamped to 0...180), passing through intermediate angles.
    @discardableResult
    public func setAngle(_ target: Double) -> [GameEvent] {
        var target = min(180, max(0, target))
        var events: [GameEvent] = []
        let before = reachable, wasPosture = posture, goalBefore = goalInReach
        laidFlatNow = false
        while angle != target && !laidFlatNow {
            var next = target > angle ? min(target, angle + Self.subStep) : max(target, angle - Self.subStep)
            // ch. 12: the third page will not fold down onto a stone under your feet, nor its paper onto you (ch. 20: nor her) — it stops
            // short at foldMin − 5 (judged on the board as it is now: a roll on the way may have changed it)
            if board.trifold && board.face == 2 && !won && next >= config.foldMin, let why = rules.flapRefusal(board, char) {
                let stop = config.foldMin - 5
                if !events.contains(.flapRefused(why)) { events.append(.flapRefused(why)) }
                // main.js: a = FOLD_MIN − 5 — it settles back to the stop even from a sub-step past it
                target = stop
                if angle == stop { break }
                next = stop
            }
            apply(next, &events)
        }
        if !won && !startedOver {
            let now = reachable
            if !now.subtracting(before).isEmpty { events.append(.connected) }
            if goalInReach && !goalBefore { events.append(.goalInReach) }
            else if now.count < before.count { events.append(.lost) }
            // the shut and the opening are where a vol. 2 dead end begins: a stone glued away, a road blocked
            // vol. 3: a roll changes the board without a close (a stone rolled into the only gap you could cross on)
            let rolled = events.contains { if case .rolled = $0 { return true } else { return false } }
            if !stuck && (rolled || (posture != wasPosture && (posture == .closed || wasPosture == .closed))) { checkDeadEnd(&events) }
        }
        return events
    }

    private func apply(_ a: Double, _ events: inout [GameEvent]) {
        let before = angle
        angle = a; rested = false; paidAngle = nil
        // won: the aha / finale shuts the book on the winning square; nothing moves, falls or is crushed any more
        // (Codex review 12: 5-7 is won leaning at (0,0) under the stone at (7,0), and the finale's close sent her home)
        if won { shade = rules.shadows(board, a); posture = rules.posture(a); return }
        if cardRules { applyCard(a, &events); return }
        // shadows move; a character standing on nothing but shadow goes with them
        var previous = shade
        // vol. 3 ch. 9: the lifted page passed upright — the loose stones roll first (a figure holds the one it stands
        // in front of, she too), and the rest of this sub-step (shadows, a ride, the crush) is judged on the rolled board
        // (check.js move: roll, then ride / fall / crush, then the press)
        if rules.passes(before, a) {
            let rolls = rules.roll(&board, fig: char)
            if !rolls.isEmpty { events.append(.rolled(rolls)); previous = rules.shadows(board, before) }
            rideSrc = nil; herRideSrc = nil
        }
        shade = rules.shadows(board, a)
        var dead = false, slid = false
        let wasShut = posture == .closed
        if let to = rules.hinged(board, char, &rideSrc, wasShut: wasShut, before: previous, now: shade, a) {
            if to.c != char.c { char = to; trail.append(to); events.append(.slid(to: to)); slid = true }
            if let her = board.her {   // vol. 5: then she, by the same rules
                if let to = rules.hinged(board, her, &herRideSrc, wasShut: wasShut, before: previous, now: shade, a) {
                    if to.c != her.c { board.her = to; events.append(.herSlid(to: to)); slid = true }
                } else {
                    events.append(.herFell(rules.crushCause(board, her, a).flatMap { Rules.HerCause(rawValue: $0.rawValue) } ?? .fell, at: her))
                    dead = true
                }
            }
        } else {
            // crushed only where the stone really comes down: on the figure's own square (design-review-ch4 §3.1:
            // a shadow giving way under you at the shut is a fall, and only a crush gets the dent)
            if rules.offBook(board, char, a) { events.append(.offBook) }
            events.append(.fell(crushed: rules.crushed(board, char, a)))
            dead = true
        }
        if dead {
            sendHome(&events)
            if laidFlatNow { return }
        } else if slid {
            // a ride that lands on her square delivers it, as the solver already counts it (Codex review 20 #4). Asked once both of
            // you have been carried: under two lamps you may trade places
            checkWin(&events)
        }
        if Set(shade.keys) != Set(previous.keys) { events.append(.shadeChanged) }
        let next = rules.posture(a)
        if next != posture {
            let prev = posture
            posture = next
            events.append(.postureChanged(from: prev, to: next))
            if next == .closed {
                let stamps = rules.stamp(&board)
                stamps.forEach { events.append(.stamped($0)) }; closedOnce = true
                carry(stamps, &events)
                lastCloseStep = trail.count - 1
                // ch. 12: the third page pressed down onto the right page. The solver (check.js flapOf) reads a folded third
                // page as the folded leaf at once (face 3): re-read the figure the same way, staying in the third page's view
                if board.trifold && board.face == 2 {
                    var leaf = board; leaf.face = 3
                    func again(_ fig: Cell) -> Cell { rules.flapOut(board, fig, folded: true).map { rules.flapIn(leaf, $0) } ?? fig }
                    char = again(char); board.her = board.her.map(again)   // ch. 20: she too
                }
            }
            checkWin(&events)
        }
    }

    /// A death. On volumes 1–4 the figure goes back to the start, and the board and the book stay as they are (logic.js restart, without
    /// the board). Where the level starts again as it began, the book flat, the move that killed ends here (`.laidFlat`):
    /// - a trifold (ch. 12): the start may be under the folded third page, or in another view (main.js fall → F.restart, angle 0);
    /// - a level where she answers (vol. 5, design-ch17.md: either of you dead, the whole level again). The board must not keep what the
    ///   fatal press did: letting her be crushed would seal the wax for nothing.
    private func sendHome(_ events: inout [GameEvent]) {
        guard board.trifold || level.isReply else {
            char = board.start; trail = [board.start]; lastCloseStep = 0; rideSrc = nil
            return
        }
        if !level.isReply { tally.leave(for: angle) }
        board = try! Board(level: level, columnsPerPage: config.columnsPerPage)
        char = board.start; trail = [board.start]; lastCloseStep = 0; rideSrc = nil; herRideSrc = nil
        angle = 0; posture = rules.posture(0); shade = rules.shadows(board, 0)
        closedOnce = false; stuck = false; laidFlatNow = true
        if level.isReply {   // the same as `restart`, the count too; one save may hold several deaths, and is from before the first
            if let last = undoStack.indices.last, undoStack[last].tally == nil { undoStack[last].tally = tally }
            tally = FoldTally(restAngle: 0)
        } else { tally.rebase(0) }
        events.append(.laidFlat)
    }

    /// The card is only ever open or shut (no lamp, no loose stones): main.js setAngle and press.
    private func applyCard(_ a: Double, _ events: inout [GameEvent]) {
        if a <= 90 { pressed = false }
        let next = rules.posture(a)
        if a >= rules.config.foldMin && !pressed {
            pressed = true
            if rules.crushed(board, char, a) {
                events.append(.fell(crushed: true))
                char = board.start; trail = [board.start]; lastCloseStep = 0
            } else {
                rules.stamp(&board).forEach { events.append(.stamped($0)) }
                closedOnce = true
                lastCloseStep = trail.count - 1
            }
        }
        guard next != posture else { return }
        events.append(.postureChanged(from: posture, to: next))
        posture = next
        checkWin(&events)
    }

    /// Vol. 3 ch. 10: after a press, the figure goes where the crane it stood on flew (logic.js `carried`); vol. 5: then she.
    private func carry(_ stamps: [Rules.Stamp], _ events: inout [GameEvent]) {
        let to = rules.carried(stamps, char)
        if to != char { char = to; trail.append(to); events.append(.carried(to: to)) }
        guard let her = board.her else { return }
        let hers = rules.carried(stamps, her)
        if hers != her { board.her = hers; events.append(.herCarried(to: hers)) }
    }

    /// Vol. 2 dead ends: glue (a stone glued away), a third page (a turn that blocks a stack) or wet ink (a blot that
    /// grew over the road or spoiled the glue) can end the level. Wet ink and turns change the board press by press, so
    /// those levels are checked against the live board, not "the start board stamped once" (Codex review 19 #1).
    /// Where she answers your steps (vol. 5) the app asks `lostRoad`.
    private func checkDeadEnd(_ events: inout [GameEvent]) {
        let all = level.map.joined(), wet = all.contains("I") || all.contains("r") || all.contains("h") || all.contains("~")   // wet ink, loose stones, cranes, ice (ch. 13): the live board
        guard !stuck, !won, !level.isReply, all.contains("g") || board.pages > 2 || wet else { return }
        let solver = Solver(config)
        let ok = board.pages > 2 || wet
            ? solver.canStillWin(level, board: board, from: char, angle: posture == .closed ? 180 : angle, riding: rideSrc, herRiding: herRideSrc)
            : solver.canStillWin(level, from: char, angle: posture == .closed ? 180 : angle, closedOnce: closedOnce, riding: rideSrc, her: board.her, herRiding: herRideSrc)
        if !ok { stuck = true; events.append(.deadEnd) }
    }

    /// Where she answers, a level is most often lost by where the two of you stand, and that is not news to break to anyone: only a board that has
    /// changed for good (wax, glue, a stone that rolled into the road) is, and only as the book comes to rest flat, not on the press,
    /// which has its own moment. nil: nothing to ask (or it has been said). The answer is the app's to work out off the main thread
    /// and to hand back to `noteLost`.
    public var lostRoad: LostRoad? {
        guard level.isReply, !stuck, !won, angle == 0, !onFlap else { return nil }
        let fresh = beginning
        var again = board; again.her = fresh.her; again.face = 0   // the beginning's squares are those of the book laid out
        guard again != fresh else { return nil }
        return LostRoad(now: live, fromStart: LivePosition(config: config, board: again, cell: fresh.start, angle: 0, riding: nil, herRiding: nil, owesRest: hasIce, beginning: fresh))
    }
    /// The board is lost for good and that is being said, once: an undo that stays on this same board does not have it said again.
    public func noteLost() {
        stuck = true
        func still(_ b: Board) -> Bool { var b = b; b.her = board.her; b.face = board.face; return b == board }
        for i in undoStack.indices.reversed() { guard still(undoStack[i].board) else { break }; undoStack[i].stuck = true }
    }

    // MARK: ice (vol. 4 ch. 13 「冰」, main.js rest)

    /// The level has a river: rests melt, flat freezes (the app calls `rest()` once the page has settled).
    public var hasIce: Bool { level.hasIce }

    /// The ice that would melt if the page came to rest here now (the app's mist while the rest is pending).
    public var meltWouldTake: [Cell] {
        guard !won, board.grid.contains(where: { $0.contains(.ice) }), !(board.trifold && board.face == 2) else { return [] }
        return rules.wouldMelt(board, angle)
    }

    /// What the app owes a page that has stopped moving: nothing, `rest()` at once (flat: the water freezes), or `rest()` after its
    /// pause, if nothing moves the page meanwhile (the lamp window: ice is about to melt, or she stands on water).
    public enum RestDue: Sendable { case none, now, afterPause }
    /// Ask when the page has stopped: by itself, or (`afterUndo`) because an undo or a called-off drag put it back. An undo owes the
    /// rest only if it never came at that angle — the next move, or the finger, was quicker than the pause (issue #4: the ice then
    /// stayed for good). One that has had its effect is not repeated: she may be standing on a shadow over the water by now.
    /// Asking tells: where there is nothing to wait for, the page has rested by this.
    public func restDue(afterUndo: Bool = false) -> RestDue {
        guard hasIce, !won, !(afterUndo && rested) else { return .none }
        if angle == 0 { return .now }
        if rules.lit(angle) && (!meltWouldTake.isEmpty || onWater(char) || onWater(board.her)) { return .afterPause }
        rested = true
        return .none
    }

    private var beginning: Board { try! Board(level: level, columnsPerPage: config.columnsPerPage) }
    /// Everything that decides whether, and how, the level can still be won from here.
    public var live: LivePosition {
        LivePosition(config: config, board: board, cell: char, angle: angle, riding: rideSrc, herRiding: herRideSrc, owesRest: hasIce && !rested && !won && !onFlap, beginning: beginning)
    }

    private func onWater(_ fig: Cell?) -> Bool { fig.map { rules.meltedUnder(board, $0) } ?? false }

    /// The page came to REST (main.js `rest`, on 'settle': the finger let go and the page settled, a button landed, a
    /// VoiceOver adjustment arrived — every input the same beat; a folding phone's hinge is not an input). Leaning in the
    /// lamp window, the lit page's unshadowed ice melts (under her feet: she falls, back to the start, the book where it
    /// is; on a trifold or in vol. 5 the level starts again, `.laidFlat`); laid flat, the water freezes back. Moving melts nothing — only the rest does. Part of the move that brought the
    /// page here: the app's undo snapshot for that move covers it.
    @discardableResult
    public func rest() -> [GameEvent] {
        guard !won, !(board.trifold && board.face == 2) else { return [] }
        rested = true; laidFlatNow = false
        var events: [GameEvent] = []
        let before = reachable, goalBefore = goalInReach
        if rules.lit(angle) {
            let cells = rules.melt(&board, angle)
            // main.js rest / check.js sweep: standing on water at a lamp-window rest drowns, new melt or not (Codex P2)
            guard !cells.isEmpty || onWater(char) || onWater(board.her) else { return [] }
            payFold()
            if !cells.isEmpty { events.append(.melted(cells)) }
            shade = rules.shadows(board, angle)
            if onWater(char) {
                events.append(.drowned)
                events.append(.fell(crushed: false))
                sendHome(&events)
            } else if let her = board.her, onWater(her) {
                events.append(.herFell(.melt, at: her))
                sendHome(&events)
            }
            if startedOver { return events }
        } else if angle == 0 {
            let cells = rules.freeze(&board)
            guard !cells.isEmpty else { return [] }
            payFold()
            events.append(.froze(cells))
            shade = rules.shadows(board, angle)
        } else { return [] }
        let now = reachable
        if !now.subtracting(before).isEmpty { events.append(.connected) }
        if goalInReach && !goalBefore { events.append(.goalInReach) }
        else if now.count < before.count { events.append(.lost) }
        if !stuck { checkDeadEnd(&events) }
        return events
    }

    // MARK: the second crease (vol. 3 ch. 12 「三折」, main.js switchCrease)

    /// Why the other crease cannot be taken now: `bookFirst` (the book is not flat), `flapFirst` (the third page is
    /// neither flat nor folded all the way), or the third page's own refusal (`stone` / `cover`, or hers, it would not lie folded).
    public enum CreaseBlock: Equatable, Sendable { case notTrifold, bookFirst, flapFirst, flap(Rules.FlapBlock?) }
    public var creaseBlock: CreaseBlock? {
        guard board.trifold else { return .notTrifold }
        if board.face != 2 { return angle > 3 ? .bookFirst : nil }
        let folded = angle >= config.foldMin
        if !folded && angle > 3 { return .flapFirst }
        // the third page's own refusals are about folding it down: laid flat, the book's crease can always be taken back
        // (Codex review 26; main.js asks flapBlock either way — port upstream)
        let why = folded ? rules.flapRefusal(board, char) : nil
        if rules.flapOut(board, char, folded: folded) == nil || why != nil { return .flap(why) }
        if let her = board.her, rules.flapOut(board, her, folded: folded) == nil { return .flap(.herStone) }
        return nil
    }
    /// Which crease the hinge in view turns: true = the third page's own (face 2).
    public var onFlap: Bool { board.trifold && board.face == 2 }

    /// 「第三页」: take hold of the other crease — the third page only while the book lies flat, the book only while the third
    /// page lies flat or folded all the way onto the right page (logic.js flapIn / flapOut). Re-reads the figure, her and the
    /// trail in the new view; the hinge in view starts at the third page's angle (0 flat, 180 folded) or at the book's 0.
    /// Refused ([.blocked], nothing changes) per `creaseBlock`. Costs no 折数 (the move of a crease does). Call pushUndo first.
    @discardableResult
    public func switchCrease() -> [GameEvent] {
        guard !won, creaseBlock == nil else { return [.blocked] }
        payFold()
        let old = board, toFace: Int
        if board.face != 2 {
            let folded = board.face == 3
            char = rules.flapIn(board, char); toFace = 2
            board.her = board.her.map { rules.flapIn(board, $0) }
            board.face = 2; angle = folded ? 180 : 0
        } else {
            let folded = angle >= config.foldMin
            char = rules.flapOut(board, char, folded: folded)!; toFace = folded ? 3 : 0
            board.her = board.her.flatMap { rules.flapOut(board, $0, folded: folded) }
            board.face = toFace; angle = 0
        }
        trail = trail.map { relay($0, from: old, to: toFace) }
        posture = rules.posture(angle); shade = rules.shadows(board, angle); rideSrc = nil; herRideSrc = nil
        tally.rebase(angle)
        var events: [GameEvent] = [.creased(face: toFace)]
        checkWin(&events)
        return events
    }

    /// A trail cell read in the other view (never fails: a cell with no square there keeps a column off the pages).
    private func relay(_ c: Cell, from old: Board, to face: Int) -> Cell {
        if face == 2 { return rules.flapIn(old, c) }
        let x = c.c + config.columnsPerPage
        if face == 0 { return Cell(x, c.r) }
        let n = config.columnsPerPage
        return Cell(x < 2 * n ? x : 4 * n - 1 - x, c.r)
    }

    // MARK: turning the page

    /// 「翻」: turn the closed book over (logic.js flip). Refused (returns [.blocked], nothing changes) unless closed, on
    /// the left page, in a three-page book — read `flipBlock` for the reason. The press stamps like a close; a stone on
    /// the new facing page over the figure (or over her: `.herFell`) restarts the level: grids and face as they began, the figure on the start
    /// (else on 6-3, whose start lies under a third-page stone, the next opening crushes her again). The book stays
    /// shut (vol. 5: it lies flat, `.laidFlat`) and undo still steps back to before the turn. Call pushUndo first.
    @discardableResult
    public func flip() -> [GameEvent] {
        guard !won, flipBlock == nil else { return [.blocked] }
        payFold()
        let before = reachable, goalBefore = goalInReach
        var turned = board; turned.face ^= 1
        let hers = board.her.flatMap { her in rules.crushCause(turned, her, config.foldMin).map { GameEvent.herFell($0 == .glue ? .glue : .stone, at: her) } }   // judged with you, before the press
        let (stamps, crush) = rules.flip(&board, char)
        var events: [GameEvent] = [.flipped(face: board.face)]
        if crush != nil || hers != nil {
            events.append(crush.map { .flipCrushed($0) } ?? hers!)
            if level.isReply { sendHome(&events); return events }
            board = try! Board(level: level, columnsPerPage: config.columnsPerPage)
            char = board.start; trail = [board.start]; lastCloseStep = 0; closedOnce = false; stuck = false
        } else {
            stamps.forEach { events.append(.stamped($0)) }
            closedOnce = true
            carry(stamps, &events)   // vol. 3 ch. 10: a crane under your feet flies to the page you turned to, with you
        }
        shade = rules.shadows(board, angle); rideSrc = nil; herRideSrc = nil
        checkWin(&events)
        if !won {
            let now = reachable
            if !now.subtracting(before).isEmpty { events.append(.connected) }
            if goalInReach && !goalBefore { events.append(.goalInReach) }
            else if now.count < before.count { events.append(.lost) }
            checkDeadEnd(&events)
        }
        return events
    }

    // MARK: walking

    /// Take one step to a neighbouring cell; where she answers (vol. 5) she takes hers. Returns [.blocked] if it is not a neighbour,
    /// [.refusedTogether] if the wax does not take you both (ch. 19).
    @discardableResult
    public func step(to n: Cell) -> [GameEvent] {
        guard !won, neighbours.contains(n) else {
            if !won, walkBlock == nil, let hers = rules.together(board, char, n, posture, shade) { return [.refusedTogether(yours: n, hers: hers)] }
            return [.blocked]
        }
        payFold()
        let answer = rules.echo(board, from: char, to: n, posture, shade)
        let block = answer == nil ? rules.echoBlock(board, from: char, to: n, posture, shade) : nil
        char = n
        if cardRules, trail.count > 1, trail[trail.count - 2] == n { trail.removeLast(); lastCloseStep = min(lastCloseStep, trail.count - 1) }
        else { trail.append(n) }
        rideSrc = board[n].isFloor ? nil : shade[n]
        var events: [GameEvent] = [.stepped(to: n)]
        if let to = answer {
            board.her = to; herRideSrc = board[to].isFloor ? nil : shade[to]
            events.append(.herStepped(to: to))
        } else if let block { events.append(.herWaited(facing: block.facing, why: block.why)) }
        checkWin(&events)
        return events
    }

    /// The square one step (dc, dr) away, or nil (`Rules.stepBlock` says why): shut, dc counts stacks; open, the step towards the crease from
    /// half of a sealed pair is the step across it, when there is no square beside it to go to (logic.js / engine.js neighbourAt).
    public func neighbour(dc: Int, dr: Int) -> Cell? {
        let shut = posture == .closed, at = char, nb = neighbours
        func col(_ x: Cell) -> Int { shut ? rules.proj(x.c) : x.c }
        if let n = nb.first(where: { col($0) == col(at) + dc && $0.r == at.r + dr }) { return n }
        guard !shut, dr == 0, dc == (rules.isRight(at.c) ? -1 : 1), let over = rules.bridge(board, at), nb.contains(over) else { return nil }
        return over
    }
    /// Take one step in a direction. A refused one returns [.blocked] or [.refusedTogether], as `step(to:)` does.
    @discardableResult
    public func step(dc: Int, dr: Int) -> [GameEvent] {
        if let n = neighbour(dc: dc, dr: dr) { return step(to: n) }
        return posture == .closed ? [.blocked] : step(to: Cell(char.c + dc, char.r + dr))   // shut, dc is no column: nothing to try
    }

    /// Walk the whole way at once (tests, VoiceOver), or to the first step that is refused (D9: a win on the way, and from ch. 19 on
    /// the wax). nil if unreachable.
    @discardableResult
    public func walk(to target: Cell) -> [GameEvent]? {
        guard let path = path(to: target) else { return nil }
        var events: [GameEvent] = []
        for n in path {
            let ev = step(to: n)
            events += ev
            if won || char != n { break }
        }
        return events
    }

    private func checkWin(_ events: inout [GameEvent]) {
        guard !won, rules.isWin(board, char, posture) else { return }
        won = true
        if let how = rules.meeting(board, char, posture) { events.append(.met(how)) }
        events.append(.won)
    }

    // MARK: undo

    /// `goingTo`: where the page is still turning to, if it is (a finger or a button that cuts a turn short).
    public func pushUndo(goingTo: Double? = nil) {
        undoStack.append(Snapshot(board: board, char: char, angle: angle, trail: trail, closedOnce: closedOnce, stuck: stuck,
                                  lastCloseStep: lastCloseStep, pressed: pressed, rested: rested, rideSrc: rideSrc, herRideSrc: herRideSrc,
                                  goingTo: goingTo, owedFrom: owesFold ? tally.restAngle : nil, stop: tally.stop))
        if undoStack.count > 200 { undoStack.removeFirst() }
    }

    /// The game moved on since the last pushUndo (a key used, ink printed, a stone glued, a step, a fall), even if the
    /// hinge came back to where it was: the snapshot must stay (Codex review 11).
    public var changedSinceUndo: Bool {
        guard let s = undoStack.last else { return false }
        return s.board != board || s.char != char || s.trail != trail || s.closedOnce != closedOnce || s.stuck != stuck || s.tally != nil   // a death from the start: only the count began again
    }

    /// How many positions there are to go back to: what the app remembers beside each of them is found by it.
    public var undoDepth: Int { undoStack.count }

    /// Forget the last pushUndo (a drag that ended where it started).
    public func dropUndo() { _ = undoStack.popLast() }

    /// The player's undo: the last move taken back. Where the page would then owe a rest (`restDue`) that drowns you (or her, vol. 5), it goes on to the
    /// position before: the player asked to go back, not to die 300 ms later at an angle the page only passed through. So it does where
    /// the page was on its way to come down on either of you.
    @discardableResult
    public func undo() -> Bool {
        guard takeBack() else { return false }
        while (owedRestDrowns || turningKills) && takeBack() {}
        return true
    }
    /// The turn the page was in the middle of (`goingTo`), let go on from here, would be the death of you or of her.
    public var turningKills: Bool {
        guard let to = goingTo, !won, let g = try? FoldGame(level: level, config: config) else { return false }
        g.place(board, char, angle: angle, riding: rideSrc, herRiding: herRideSrc)
        return (g.setAngle(to) + g.rest()).contains { if case .fell = $0 { true } else if case .herFell = $0 { true } else { false } }
    }
    private var owedRestDrowns: Bool {
        guard hasIce, !rested, !won, !onFlap, rules.lit(angle) else { return false }
        return [char, board.her].contains { fig in onWater(fig) || fig.map(meltWouldTake.contains) == true }   // either death is both of yours
    }

    /// Exactly the last move taken back: a drag that is called off (it ends where it began, whatever is owed there).
    @discardableResult
    public func takeBack() -> Bool {
        guard let s = undoStack.popLast() else { return false }
        board = s.board; char = s.char; angle = s.angle; trail = s.trail; closedOnce = s.closedOnce; stuck = s.stuck
        lastCloseStep = s.lastCloseStep; pressed = s.pressed; rested = s.rested; goingTo = s.goingTo
        if let t = s.tally { tally = t }
        // ch. 12: a crease switch rebased the rest angle into the other hinge's degrees — undoing it must rest at the
        // restored hinge's angle again, or the next move of that hinge is not counted (Codex review 26)
        else if board.trifold { tally.rebase(s.owedFrom ?? angle) }
        if let from = s.owedFrom { paidAngle = nil; tally.stopped(at: angle, from: from, earlier: s.stop) } else { paidAngle = angle; tally.stop = nil }
        posture = rules.posture(angle); shade = rules.shadows(board, angle); rideSrc = s.rideSrc; herRideSrc = s.herRideSrc; won = false
        return true
    }

    /// The positions behind this one, for finding the last that can still be won (docs/plan-1.2.md C1).
    public var wayBack: WayBack {
        let first = beginning
        return WayBack(level: level, config: config, positions: undoStack.map { s in
            .init(live: LivePosition(config: config, board: s.board, cell: s.char, angle: s.angle, riding: s.rideSrc, herRiding: s.herRideSrc,
                                     owesRest: hasIce && !s.rested, beginning: first), goingTo: s.goingTo)
        })
    }
    /// As many undos in one, exactly (`WayBack.moves` never points at a position an undo would not stop at).
    @discardableResult
    public func undo(_ moves: Int) -> Bool {
        guard moves > 0, moves <= undoStack.count else { return false }
        for _ in 0..<moves { takeBack() }
        return true
    }

    /// The player's 「重新开始」: the level as it began (grids and face, the figure on the start, the trail, the book
    /// flat) — but undoable: the state before is pushed first, so one undo steps back to before the restart and the
    /// older history is still there under it. `keepingFolds`: not a new try but the longest way back there is (further than undo remembers);
    /// like any undo it gives no fold back.
    public func restart(goingTo: Double? = nil, keepingFolds: Bool = false) {
        pushUndo(goingTo: goingTo)
        undoStack[undoStack.count - 1].tally = tally
        if keepingFolds { tally.rebase(0) } else { tally = FoldTally(restAngle: 0) }
        board = try! Board(level: level, columnsPerPage: config.columnsPerPage)
        char = board.start; trail = [board.start]; lastCloseStep = 0; angle = 0; posture = rules.posture(0); shade = rules.shadows(board, 0)
        rideSrc = nil; herRideSrc = nil; won = false; closedOnce = false; stuck = false; pressed = false; rested = true
    }

    /// For SolverEngineParityTests: the game in the middle of a level, on `board` as it lies at `angle`, nothing to undo. It counts as
    /// `stuck` already, so no move asks the solver whether the level can still be won.
    func place(_ board: Board, _ figure: Cell, angle: Double, riding src: Int? = nil, herRiding herSrc: Int? = nil) {
        self.board = board; char = figure; trail = [figure]; lastCloseStep = 0; self.angle = angle
        posture = rules.posture(angle); shade = rules.shadows(board, angle); rideSrc = src; herRideSrc = herSrc
        won = false; closedOnce = false; stuck = true; rested = true; undoStack = []; tally.stop = nil
    }

    public func reset() {
        board = try! Board(level: level, columnsPerPage: config.columnsPerPage)
        char = board.start; trail = [board.start]; lastCloseStep = 0; angle = 0; posture = .open; shade = [:]; rideSrc = nil; herRideSrc = nil; won = false; undoStack = []
        tally = FoldTally()
        closedOnce = false; stuck = false; pressed = false; rested = true
    }
}
