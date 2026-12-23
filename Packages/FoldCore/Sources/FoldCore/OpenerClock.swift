/// The time of a chapter opener's small book: it plays once and stops. Seconds since it started, in and out.
public struct OpenerClock: Equatable, Sendable {
    public let duration: Double
    /// Reduce Motion: it never plays, the last frame is there from the start.
    public let still: Bool

    public init(duration: Double, still: Bool = false) { self.duration = duration; self.still = still }

    /// The moment to draw: from the first frame (also before it has started) to the last, and never past it.
    public func time(_ elapsed: Double?) -> Double { still ? duration : min(duration, max(0, elapsed ?? 0)) }

    /// How long it still moves; 0: nothing is left to draw again.
    public func left(_ elapsed: Double) -> Double { still ? 0 : max(0, duration - max(0, elapsed)) }
}
