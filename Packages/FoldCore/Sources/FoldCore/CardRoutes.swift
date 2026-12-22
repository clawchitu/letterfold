import Foundation

/// The Christmas card's own walks and hints (the web card's main.js `wander`, solve.js). The book never calls these.
extension FoldGame {
    /// Of all the ways to `goal` within six steps of the shortest, one of those that swing widest from side to side and do not
    /// turn back down, picked by `rng`: no two players' ribbons need be the same. The shortest way when it is under four steps.
    public func wander<R: RandomNumberGenerator>(to goal: Cell, using rng: inout R) -> [Cell]? {
        guard let short = path(to: goal) else { return nil }
        guard short.count >= 4 else { return short }
        let shut = posture == .closed
        func key(_ c: Cell) -> Cell { shut ? Cell(rules.proj(c.c), c.r) : c }
        let end = key(goal), limit = short.count + 6
        // squares still to go, from every square: what the search below may not run out of
        var dist = [end: 0], queue = [end], q = 0
        while q < queue.count {
            let x = queue[q]; q += 1
            for (dc, dr) in Rules.dirs {
                let n = Cell(x.c + dc, x.r + dr)
                guard n.c >= 0, n.c < (shut ? rules.n : 2 * rules.n), n.r >= 0, n.r < board.h, dist[n] == nil,
                      shut || rules.isRight(n.c) == rules.isRight(x.c), rules.cellBlock(board, n.c, n.r, posture, shade) == nil else { continue }
                dist[n] = dist[x]! + 1; queue.append(n)
            }
        }
        var near: [Cell: [Cell]] = [:], been: Set<Cell> = [key(char)], way: [Cell] = [], found: [[Cell]] = []
        func go(_ x: Cell) {
            if key(x) == end { found.append(way); return }
            if found.count > 3000 { return }
            let ns = near[x] ?? rules.neighbours(board, x, posture, shade)
            near[x] = ns
            for n in ns {
                let k = key(n)
                if been.contains(k) || way.count + 1 + (dist[k] ?? 99) > limit { continue }
                been.insert(k); way.append(n); go(n); way.removeLast(); been.remove(k)
            }
        }
        go(char)
        let swings = found.map { w in
            var v = 0, o = char
            for p in w { v += abs(p.c - o.c) - 6 * max(0, p.r - o.r); o = p }
            return v
        }
        guard let most = swings.max() else { return short }
        return zip(found, swings).filter { Double($0.1) >= Double(most) * 0.75 }.map(\.0).randomElement(using: &rng) ?? short
    }

    /// The cheapest way to her from here, for the hint: hinge moves first, then steps, the card only ever open or shut. As the
    /// levels' `solution`: [c, r, fold angle, stamped, 0], the first where the figure is. When closing now costs no more than
    /// walking first, it closes: that is what there is to learn. nil: no way (the card's levels have no dead end).
    public func cardSolution() -> [[Int]]? {
        let shut = posture == .closed
        guard let a = cardSearch(board, shut: shut) else { return nil }
        if !shut && !rules.crushed(board, char, 180) {
            var b = board
            _ = rules.stamp(&b)
            if let next = cardSearch(b, shut: true), next.cost + 100 <= a.cost { return [[char.c, char.r, 0, 0, 0]] + next.path }
        }
        return a.path
    }

    private struct CardState: Hashable { var cell: Cell, shut: Bool, k: Int }

    private func cardSearch(_ from: Board, shut: Bool) -> (path: [[Int]], cost: Int)? {
        // grids[k]: the board after k more closes, until a close changes nothing
        var grids = [from]
        while grids.count < 20 {
            var g = grids.last!
            _ = rules.stamp(&g)
            if g == grids.last! { break }
            grids.append(g)
        }
        let start = CardState(cell: char, shut: shut, k: 0)
        var cost = [start: 0], prev: [CardState: CardState] = [:], done: Set<CardState> = []
        var buckets = [0: [start]], c = 0
        while c <= buckets.keys.max()! {
            defer { c += 1 }
            var i = 0
            while i < buckets[c, default: []].count {
                let x = buckets[c]![i]; i += 1
                guard cost[x] == c, done.insert(x).inserted else { continue }
                let g = grids[x.k], p: Posture = x.shut ? .closed : .open
                if rules.isWin(g, x.cell, p) {
                    var path = [x]
                    while let b = prev[path[0]] { path.insert(b, at: 0) }
                    return (path.map { [$0.cell.c, $0.cell.r, $0.shut ? 180 : 0, $0.shut || $0.k > 0 ? 1 : 0, 0] }, c)
                }
                var next = rules.neighbours(g, x.cell, p, [:]).map { (CardState(cell: $0, shut: x.shut, k: x.k), 1) }
                if x.shut { next.append((CardState(cell: x.cell, shut: false, k: x.k), 100)) }
                else if !rules.crushed(g, x.cell, 180) { next.append((CardState(cell: x.cell, shut: true, k: min(grids.count - 1, x.k + 1)), 100)) }
                for (n, w) in next where cost[n].map({ c + w < $0 }) ?? true {
                    cost[n] = c + w; prev[n] = x; buckets[c + w, default: []].append(n)
                }
            }
        }
        return nil
    }
}
