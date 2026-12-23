/// The way back out of a lost position: how many moves to take back so that the level can be won again (docs/plan-1.2.md C1). Cut loose
/// from the game, to be worked out off the main thread.
public struct WayBack: Sendable {
    struct Position: Sendable {
        let live: LivePosition
        /// The page was still turning, and an undo lets it go on to there.
        let goingTo: Double?
    }
    let level: Level, config: FoldConfig
    /// Oldest first; the position now is not among them.
    let positions: [Position]

    /// The fewest moves to take back, or nil if none of what is remembered can be won. Asked only where the position now is lost. What is
    /// lost stays lost along a line of moves, so halving finds the last position that is still open; only starting over breaks the line,
    /// and the beginning can always be won, so the search begins at the last time the level stood as it began. An undo, though,
    /// lets a page that was caught on its way turn on to where it was going: where that loses it, one further back.
    public func moves(stop: () -> Bool = { false }) -> Int? {
        guard let start = try? FoldGame(level: level, config: config).live, !positions.isEmpty else { return nil }
        var good = positions.lastIndex { $0.live.board == start.board && $0.live.cell == start.cell && $0.live.angle == 0 } ?? 0, lost = positions.count
        while lost - good > 1, !stop() {
            let mid = (good + lost) / 2
            if positions[mid].live.isOpen(stop: stop) { good = mid } else { lost = mid }
        }
        while good >= 0, !stop() {
            if canWin(positions[good], stop: stop) { return stop() ? nil : positions.count - good }
            good -= 1
        }
        return nil
    }

    /// Can it be won from where an undo to it comes to rest? Not where that would be the death of either of you.
    func canWin(_ p: Position, stop: () -> Bool = { false }) -> Bool {
        guard let g = try? FoldGame(level: level, config: config) else { return false }
        let l = p.live
        g.place(l.board, l.cell, angle: l.angle, riding: l.riding, herRiding: l.herRiding)
        let events = (p.goingTo.map { g.setAngle($0) } ?? []) + (l.owesRest || p.goingTo != nil ? g.rest() : [])
        guard !events.contains(where: { if case .fell = $0 { true } else if case .herFell = $0 { true } else { false } }) else { return false }
        return g.live.route(stop: stop) != nil
    }
}
