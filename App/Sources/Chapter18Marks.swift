import SwiftUI
import FoldCore

// Ch. 18 「渡」 (fold-proto design-ch18.md; docs/plan-1.2.md §4.2): the hinge moves one of you and not the other. FoldCore says who rode,
// who flew and where the stones went; this file is what that feels like, and the pose the camera takes so that it can be seen.

extension GameModel {
    // MARK: she is a brake

    /// The hinge passed upright: did a loose stone stop for her? Asked of the engine's own roll, with her and without her on the board as it
    /// was before the crossing. Call it before the new board is taken over.
    func noteHerBrake(before: Double) {
        guard her != nil, rules.passes(before, angle) else { return }
        var with = board, without = board
        without.her = nil
        let rolls = rules.roll(&with, fig: char)
        guard rules.roll(&without, fig: char).contains(where: { !rolls.contains($0) }) else { return }
        herNews.braked = true   // said once the page rests (`herFoldWords`), after what the other stones did
        haptics.rollHeld()
        show(L10n.t("herBrake"), speak: false)
        herLampSwings()
    }

    /// A stone stopped at her feet, or (ch. 20) the third page above her: her lamp swings until it has died away.
    func herLampSwings() {
        guard !settings.motionReduced else { return }
        herPose.joltAt = .now
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(HerPose.joltFor))
            if let self, let at = self.herPose.joltAt, Date.now.timeIntervalSince(at) >= HerPose.joltFor { self.herPose.joltAt = nil }
        }
    }

    // MARK: a stack that is paper on one side only puts whoever walks it on that page

    /// Shut, two people in one stack may be on different pages, and nothing on screen says which until the book opens. So the pages are
    /// compared then: changed over, or both on one page where they were not before. Asked with where a move has left you both: a crane that
    /// took her across has said so itself, one that took you (`from` is where you stood) has not.
    func noteSides(shut: Bool, opened: Bool, from: Cell, you: Cell, her: Cell?) {
        guard let her else { return }
        let now = (you: rules.isRight(you.c), her: rules.isRight(her.c))
        if shut {
            herNews.sidesAtShut = .init(you: now.you, her: now.her)
            if now.you == now.her && rules.isRight(from.c) != now.you { herNews.sides = .together }   // said as the page rests, once
            return
        }
        guard opened, let was = herNews.sidesAtShut else { return }
        if now.you != was.you && now.her != was.her && now.you != now.her { herNews.sides = .swapped }
        else if now.you == now.her && was.you != was.her { herNews.sides = .together }
    }

    /// Just before the game remembers a position: what was known of your pages there goes with it. An undo or a drag that is called off can
    /// come back into the shut book, and where you stand by then does not say where you stood as it shut.
    func rememberSides() {
        while sidesBehind.count > game.undoDepth { sidesBehind.removeLast() }
        while sidesBehind.count < game.undoDepth { sidesBehind.append(nil) }
        sidesBehind.append(herNews.sidesAtShut)
        if sidesBehind.count > 200 { sidesBehind.removeFirst() }   // as the game's own
    }
    /// After it has gone back.
    func recallSides() {
        guard game.undoDepth < sidesBehind.count else { return }
        herNews.sidesAtShut = sidesBehind[game.undoDepth]
        sidesBehind.removeSubrange(game.undoDepth...)
    }

    // MARK: the shadow she rides

    /// How many squares from the crease the stone stands whose shadow carries whoever is on `c`; nil on ground, and on a bent shadow or a
    /// gate, which never slide.
    func rideDistance(_ c: Cell?) -> Double? {
        let n = config.columnsPerPage
        guard let c, !board[c].isFloor, let src = shade[c], src >= 0 else { return nil }
        return Double(src < n ? n - src : src - n + 1)
    }
    /// Of the two of you, the one the farther stone carries: the faster shadow is the one that is felt.
    func replyRide() -> Double? { [rideDistance(char), rideDistance(her)].compactMap { $0 }.max() }

    // MARK: the camera

    /// Someone stands on the lifted page and it rests just past upright: seen from the hand's 12° it is nearly edge-on there (at 70° a
    /// seventh of its height), and it has to be walked on. The camera goes up and looks at its front instead.
    static let liftedPitch = 56.0
    func looksAtLiftedPage(_ a: Double) -> Bool {
        guard level.isReply, orientation == .horizontalCrease, a >= 80, a <= 124 else { return false }
        return rules.isRight(figureCell.c) || her.map { rules.isRight($0.c) } == true
    }
    /// Where the camera goes once the page is let go at `a`.
    func restPitch(_ a: Double) -> Double { looksAtWall(a) ? Self.wallPitch : looksAtLiftedPage(a) ? Self.liftedPitch : Self.handPitch }
}
