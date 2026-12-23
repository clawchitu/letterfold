/// A level as it stands in the middle of play, cut loose from the game so that it can be solved off the main thread (docs/plan-1.2.md
/// C1). Two positions that compare equal have the same way out: an answer for one the game has left is an answer for nobody.
public struct LivePosition: Sendable, Equatable {
    public let config: FoldConfig
    /// The tiles as they are now, the face up, and where she stands.
    public private(set) var board: Board
    public private(set) var cell: Cell
    public let angle: Double
    /// Whose shadow carries you, and her (`Rules.shadows` values): not always the one a fresh look at the square would find.
    public private(set) var riding: Int?, herRiding: Int?
    /// The page has not come to rest at this angle yet, and the ice has still to melt or freeze for it.
    public private(set) var owesRest: Bool
    /// The level as it begins: what a rest that drowns either of you comes to.
    let beginning: Board

    /// The shortest way to win from here, as `Level.solution` has it (`Guide.steps` cuts it into steps), its first state being this
    /// position once the page has rested (columns as each state's own view has them). nil: no way is left. The solver's usual angles first; before giving up, every 5°, since a
    /// hand can rest the page, or be carried, where those few angles never come. `stop` (the task was cancelled): give up, the answer means nothing.
    public func route(stop: () -> Bool = { false }) -> [[Int]]? {
        guard !stop() else { return nil }
        let p = settled(), solver = Solver(config), a = p.angle >= config.foldMin ? 180 : p.angle
        func find(_ angles: [Double]) -> [Solver.Step]? {
            solver.route(board: p.board, from: p.cell, angle: a, riding: p.riding, herRiding: p.herRiding, angles: angles, stop: stop)
        }
        let found = find(Solver.angles) ?? (stop() ? nil : find(Self.everyFive))
        guard !stop() else { return nil }   // a short search is over before it asks
        return found.map { inHand(p, $0.map { s in
            [s.cell.c, s.cell.r, Int(s.angle.rounded()), s.st, s.face] + (s.her.map { [$0.c, $0.r] } ?? [])
        }) }
    }
    /// Ch. 20: the solver takes the third page lying flat or folded, its crease still in hand, for the book's own view of it. The route begins
    /// where the player is: with that crease in hand. If the book is what moves next, or either of you, taking its crease comes first.
    private func inHand(_ p: LivePosition, _ route: [[Int]]) -> [[Int]] {
        guard p.board.trifold, p.board.face == 2, let first = route.first, first[4] != 2 else { return route }
        let here = [p.cell.c, p.cell.r, Int(p.angle.rounded()), first[3], 2] + (p.board.her.map { [$0.c, $0.r] } ?? [])
        return [here] + (route.count > 1 && route[1][4] != first[4] ? route.dropFirst() : route[...])
    }
    static let everyFive: [Double] = [0] + stride(from: 90.0, through: 150, by: 5) + [180]

    /// Can the player still win from here, by moving on before the page has rested or by letting it rest first? Every position of a game that can be
    /// won has only such positions before it, back to the last time the level began.
    func isOpen(stop: () -> Bool = { false }) -> Bool {
        var moving = self; moving.owesRest = false
        if moving.route(stop: stop) != nil { return true }
        guard owesRest, !stop() else { return false }
        let rested = settled()
        return rested.angle == angle && rested.route(stop: stop) != nil   // laid flat by it: somebody drowned
    }

    /// What the rest that is still owed will make of it (`FoldGame.rest`).
    func settled() -> LivePosition {
        guard owesRest else { return self }
        var p = self; p.owesRest = false
        let rules = Rules(config)
        if rules.lit(angle) {
            _ = rules.melt(&p.board, angle)
            if rules.meltedUnder(p.board, cell) || board.her.map({ rules.meltedUnder(p.board, $0) }) == true {   // either drowns: the level starts again, laid flat
                return LivePosition(config: config, board: beginning, cell: beginning.start, angle: 0, riding: nil, herRiding: nil, owesRest: false, beginning: beginning)
            }
        } else if angle == 0 { _ = rules.freeze(&p.board) }
        return p
    }
}

/// Is the level lost for good, whoever stands where? Asked as the page comes to lie flat, and worked out off the main thread.
public struct LostRoad: Sendable {
    /// The position now, and the board as it is now with both of you back at the beginning.
    let now: LivePosition, fromStart: LivePosition
    public func isLost(stop: () -> Bool = { false }) -> Bool { now.route(stop: stop) == nil && !stop() && fromStart.route(stop: stop) == nil && !stop() }
    /// The same board, wherever the two of you have walked since: what was lost on it still is.
    public func sameBoard(_ other: LostRoad?) -> Bool { fromStart == other?.fromStart }
}
