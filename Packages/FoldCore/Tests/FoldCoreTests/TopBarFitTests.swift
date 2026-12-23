import XCTest
@testable import FoldCore

final class TopBarFitTests: XCTestCase {
    /// 「走」 is a ribbon from 600 pt on, where the squares leave it room; the phones and the Duo's outer display never have one.
    func testTheRibbonNeedsAWideWindow() {
        for w in [375.0, 402, 440, 466, 599.9] { XCTAssertFalse(TopBarFit.ribbonHangs(window: w, reach: 100, ribbon: 44), "\(w)") }
        XCTAssertTrue(TopBarFit.ribbonHangs(window: 600, reach: 556, ribbon: 44))
        XCTAssertFalse(TopBarFit.ribbonHangs(window: 600, reach: 556.5, ribbon: 44), "a square under it")
        XCTAssertTrue(TopBarFit.ribbonHangs(window: 951, reach: 835, ribbon: 44))
    }

    /// The Duo's inner display, 951 pt: two pages, the trifold, extra-large squares.
    func testTheBookStepsAsideForThePanel() {
        let two = WalkPanelPlace(window: 951, flat: 133.5...817.5, sweep: 115.6...835.4)
        XCTAssertFalse(two.onLeft); XCTAssertEqual(two.aside, -100.4, accuracy: 0.01)
        XCTAssertEqual(835.4 + two.aside, 951 - 200 - 8 - 8, accuracy: 0.01, "the farthest square, 8 pt off the panel")
        let room = WalkPanelPlace(window: 1400, flat: 400...1000, sweep: 380...1020)
        XCTAssertEqual(room.aside, 0, "room enough: the book stays")
        let three = WalkPanelPlace(window: 951, flat: 277.5...877.5, sweep: -43...994)
        XCTAssertTrue(three.onLeft); XCTAssertEqual(three.aside, 0, "nowhere to go; laid open it is clear of the panel")
        let large = WalkPanelPlace(window: 951, flat: 85.5...865.5, sweep: 65...886)
        XCTAssertEqual(large.aside, -57, "as far as the other edge allows, though the panel still covers some")
        XCTAssertFalse(WalkPanelPlace(window: 951, flat: 133.6...817.5, sweep: 115...836).onLeft, "a hair does not change the side")
    }

    #if canImport(AppKit)
    /// The title's room without the short tab, on phones 402 and 375 pt wide: centred with a gap on the left, and without the gap.
    /// The words are written out here: a new text in the app does not change what is measured.
    func testWhichTitlesGiveUpTheGap() {
        func room(_ window: Double, _ name: String, _ line: String, _ lang: String, _ scale: Double = 1) -> String {
            TopBarFit.twoLines(name: name, size: 15 * scale, line: line, lineSize: 14 * scale, lang: lang, width: window - 224) ? "gap"
                : TopBarFit.twoLines(name: name, size: 15 * scale, line: line, lineSize: 14 * scale, lang: lang, width: window - 176) ? "no gap" : "cut"
        }
        let lend = "No stone on the far page, so no shadow.", glue = "While the bridge stands the glue is out of reach: walk it in one go, all the way."
        XCTAssertEqual(room(402, "5-2 · Borrowed Stone", lend, "en"), "gap")
        XCTAssertEqual(room(375, "5-2 · Borrowed Stone", lend, "en"), "no gap")
        XCTAssertEqual(room(402, "15-4 · Roll the Lamp", "No stone shines on the mirror — roll one into place.", "en"), "no gap")
        XCTAssertEqual(room(375, "15-4 · Roll the Lamp", "No stone shines on the mirror — roll one into place.", "en"), "cut")
        XCTAssertEqual(room(402, "5-3 · Bridge and Glue", glue, "en"), "cut", "three lines are not two")
        XCTAssertEqual(room(402, "15-1 · 镜", "影子只有一格宽。放一面镜子，它就顺着河流下去。", "zh-Hans"), "gap")
        XCTAssertEqual(room(402, "16-3 · 一目", "見るだけでも代償がある。最初の一目は、最後の一歩のために。", "ja"), "no gap")
        XCTAssertEqual(room(402, "18-1 · 건너", "등불은 네 기슭에, 그림자는 그녀의 페이지에 떨어져요.", "ko"), "no gap", "Korean breaks between words")
        XCTAssertEqual(room(402, "5-2 · Borrowed Stone", lend, "en", 17.0 / 15), "no gap", "larger text")
    }
    #endif
}
