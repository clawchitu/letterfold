/// A finger's drag at the upright: loose stones roll each time the hinge crosses 90° (`Rules.passes`), and a finger resting there
/// trembles across it (issue #19). Once a drag has crossed, or if it set out from upright, crossing back counts only when the finger
/// is more than `width` past it. Only the drag has this: the engine, the solver and the buttons know nothing of it.
public struct UprightSlack: Sendable, Equatable {
    public static let width = 1.5
    /// Just short of upright, where the page counts as not standing.
    static let below = Rules.stand - 0.001

    private var standing: Bool
    private var armed: Bool

    /// `angle`: where the finger took the page.
    public init(from angle: Double) {
        standing = angle >= Rules.stand
        armed = abs(angle - Rules.stand) < Self.width
    }

    /// The angle the rules get for the angle the finger asks for. They differ by at most `width`; the page is drawn at the finger's.
    public mutating func rules(_ finger: Double) -> Double {
        let there = finger >= Rules.stand
        guard there != standing else { return finger }
        if armed && abs(finger - Rules.stand) <= Self.width { return standing ? Rules.stand : Self.below }
        standing = there; armed = true
        return finger
    }
}
