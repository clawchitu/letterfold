/// 折数 (design-review-onboarding §4 ②) counted exactly as the solver prices a solution (`Solver.solve`, the levels'
/// `expect.changes` = par): every move of the hinge that comes to rest at another angle costs one — a sweep from flat
/// to shut is one, and so is a move between two leaning angles of the same posture (3-1's 0° → 130°) — a page turn
/// costs one, steps and intermediate sweep frames cost nothing.
public struct FoldTally: Sendable, Equatable {
    /// Two resting angles closer than this are the same angle (float noise, a snap landing on its target).
    public static let tolerance = 0.5
    /// What moving the hinge from `a0` to `a1` costs (Solver.solve's edge weight).
    public static func cost(from a0: Double, to a1: Double) -> Int { abs(a0 - a1) > tolerance ? 1 : 0 }
    /// What turning the closed book over costs.
    public static let turnCost = 1

    public private(set) var count = 0
    /// The fold angle the book last came to rest at.
    public private(set) var restAngle: Double

    /// A place where the page was caught on its way and left (a drag called off, an undo), not counted yet: `from` where it last rested.
    /// Turned on the same way it is one fold with what brought it there; turned back, it was a fold of its own.
    struct Stop: Sendable, Equatable { var from, at: Double }
    var stop: Stop?

    public init(restAngle: Double = 0) { self.restAngle = restAngle }

    /// The hinge has come to rest at `angle` (only committed rests, never frames of a sweep).
    public mutating func rest(at angle: Double) {
        leave(for: angle)
        let c = Self.cost(from: restAngle, to: angle)
        if c > 0 { count += c; restAngle = angle }
    }
    /// Vol. 3 ch. 12: the other crease was taken — the hinge in view now rests at `angle` (the third page's 0 / 180, or the
    /// book's 0). Not a move: costs nothing (check.js prices the crease's moves, never the switch).
    public mutating func rebase(_ angle: Double) { restAngle = angle; stop = nil }
    /// Gone from the stop to `angle`: counted if that was back the way it came.
    mutating func leave(for angle: Double) {
        if let s = stop, Self.cost(from: s.at, to: angle) > 0, (angle - s.at) * (s.at - s.from) < 0 { count += 1; restAngle = s.at }
        stop = nil
    }
    /// Left at `angle`, on its way from `from`; `earlier`: the stop it had set out from, if it was one.
    mutating func stopped(at angle: Double, from: Double, earlier: Stop?) {
        stop = earlier
        let n = count
        leave(for: angle)
        stop = Stop(from: count > n ? restAngle : earlier?.from ?? from, at: angle)
    }
    /// The closed book was turned over.
    public mutating func turn() { count += Self.turnCost }
}
