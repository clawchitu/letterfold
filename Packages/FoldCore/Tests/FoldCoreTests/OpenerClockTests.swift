import XCTest
@testable import FoldCore

/// The openers' small books play once, end on their last frame and stop.
final class OpenerClockTests: XCTestCase {
    private let clock = OpenerClock(duration: 2.4)

    func testPlaysFromTheFirstFrameToTheLast() {
        XCTAssertEqual(clock.time(nil), 0, "before it starts: the first frame, not a glimpse of the last")
        XCTAssertEqual(clock.time(-0.01), 0, "the frame's date can be a little before the start")
        XCTAssertEqual(clock.time(1.1), 1.1)
        XCTAssertEqual(clock.time(2.4), 2.4)
        XCTAssertEqual(clock.time(60), 2.4, "never past the last frame")
    }

    func testStopsWhenItIsOver() {
        XCTAssertEqual(clock.left(0), 2.4)
        XCTAssertEqual(clock.left(-1), 2.4, "a clock set back does not make it longer")
        XCTAssertEqual(clock.left(2), 0.4, accuracy: 1e-9)
        XCTAssertEqual(clock.left(2.4), 0)
        XCTAssertEqual(clock.left(60), 0)
        // it stops only on the last frame: whenever nothing is left, that frame is the one drawn
        for e in stride(from: 0.0, through: 4, by: 0.05) where clock.left(e) == 0 { XCTAssertEqual(clock.time(e), clock.duration) }
    }

    func testReduceMotionIsTheLastFrameFromTheStart() {
        let still = OpenerClock(duration: 2.4, still: true)
        for e in [nil, 0, 1, 9] as [Double?] { XCTAssertEqual(still.time(e), 2.4) }
        XCTAssertEqual(still.left(0), 0)
    }
}
