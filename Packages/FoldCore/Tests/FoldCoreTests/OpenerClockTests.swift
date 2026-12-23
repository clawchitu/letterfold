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

    /// Ch. 11 (0.5, 1.2 of 2.0 s) and 12 (0.6, 1.4 of 2.4 s): each of the three frames is once alone on the page, the last one at the end.
    func testThreeFramesFadeIntoEachOther() {
        for (second, third, duration) in [(0.5, 1.2, 2.0), (0.6, 1.4, 2.4)] {
            func at(_ t: Double) -> [Double] { let f = OpenerClock.threeFrames(t, second: second, third: third); return [f.0, f.1, f.2] }
            XCTAssertEqual(at(0), [1, 0, 0]); XCTAssertEqual(at(second), [1, 0, 0])
            XCTAssertEqual(at(second + 0.1)[0], 0.5, accuracy: 1e-9); XCTAssertEqual(at(second + 0.1)[1], 0.5, accuracy: 1e-9)
            XCTAssertEqual(at((second + 0.2 + third) / 2), [0, 1, 0])
            XCTAssertEqual(at(third + 0.1)[1], 0.5, accuracy: 1e-9); XCTAssertEqual(at(third + 0.1)[2], 0.5, accuracy: 1e-9)
            XCTAssertEqual(at(duration), [0, 0, 1])
            for t in stride(from: 0.0, through: duration, by: 0.01) { XCTAssertEqual(at(t).reduce(0, +), 1, accuracy: 1e-9) }
        }
    }
}
