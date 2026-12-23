import XCTest
@testable import FoldCore

/// The words of the button footer and of 「下页还有 N 行」 are never cut, in any language. On Linux, from the width table (TitleWidths).
final class FooterFitTests: XCTestCase {
    /// The rows there are (LevelScreen, FooterButtons): chapters 1 and 2, from chapter 3 on, a three-page book, the trifold.
    static let keys: [(row: String, keys: [String])] = [
        ("chapter 1", ["foldMore", "foldLess", "closeAll", "openAll", "undo", "restart"]), ("chapter 3", ["foldMore", "foldLess", "pre.lean", "closeAll", "openAll", "undo", "restart"]),
        ("three pages", ["foldMore", "foldLess", "pre.lean", "closeAll", "openAll", "pre.flip", "undo"]), ("trifold", ["foldMore", "foldLess", "pre.lean", "closeAll", "openAll", "pre.third", "undo"])]
    static func rows(_ lang: String) throws -> [(row: String, words: [String])] {
        let ui = try TitleFitTests.catalog("Localizable")
        return keys.map { ($0.row, $0.keys.map { k in let w = ui(k, lang); XCTAssertFalse(w.isEmpty, "\(k) \(lang)"); return w }) }
    }
    static func set(_ words: [String], _ lang: String, room: Double, size: Double, bold: Bool = false, _ ruler: TitleRuler) throws -> (size: Double, lines: [[String]])? {
        try FooterFit.set(words, lang: lang, room: room, size: size) { try ruler.width(.init(text: $0, bold: bold, size: $1, ui: true), lang) }
    }

    /// Every row has its words from the smallest text to the cap (`.xLarge`, 15 pt) on phones 402 and 375 pt wide; were there no room, the
    /// row would show glyphs alone, which the app may do, but nobody has asked for at these sizes.
    func testEveryRowHasItsWords() throws {
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs { for (row, words) in try Self.rows(lang) { for window in [402.0, 375] { for size in [12.0, 13, 15] {
            let at = "\(row) \(lang) \(Int(window)) pt, \(size) pt", room = FooterFit.room(window, count: words.count)
            guard let set = try Self.set(words, lang, room: room, size: size, ruler) else { XCTFail("\(at): a word has no room, no words are shown"); continue }
            XCTAssertGreaterThanOrEqual(set.size, size * 0.8 - 0.01, at)
            for (w, lines) in zip(words, set.lines) {
                XCTAssertEqual(lines.joined(), w.replacingOccurrences(of: " ", with: lines.count == 2 ? "" : " "), at); XCTAssertLessThanOrEqual(lines.count, 2, at)
                for l in lines { XCTAssertLessThanOrEqual(try ruler.width(.init(text: l, bold: false, size: set.size, ui: true), lang), room, "\(at): \(l)") }
            }
            if size == 13, window == 402 { print("footer \(lang) \(row): \((set.size * 10).rounded() / 10) pt, \(set.lines.map { $0.joined(separator: "/") }.joined(separator: " "))") }
        } } } }
    }
    /// Bold Text, and a window 320 pt wide: the words are whole or away, and which rows go without is known.
    func testBoldTextAndANarrowWindow() throws {
        let ruler = TitleRuler(try .load())
        var bare: [String] = []
        for lang in TitleFitTests.langs { for (row, words) in try Self.rows(lang) { for (window, bold) in [(402.0, true), (375, true), (320, false), (320, true)] {
            let room = FooterFit.room(window, count: words.count)
            guard let set = try Self.set(words, lang, room: room, size: FooterFit.size, bold: bold, ruler) else { bare.append("\(lang) \(row) \(Int(window))\(bold ? " bold" : "")"); continue }
            for l in set.lines.joined() { XCTAssertLessThanOrEqual(try ruler.width(.init(text: l, bold: bold, size: set.size, ui: true), lang), room, "\(lang) \(row): \(l)") }
        } } }
        print("footer without words: \(bare)")
        XCTAssertTrue(bare.allSatisfy { $0.contains(" 320") }, "\(bare)")
    }
    func testAWordTooLongTakesThemAllAway() throws {
        let ruler = TitleRuler(try .load())
        XCTAssertNil(try Self.set(["Fold", "Unfoldingly", "Undo"], "en", room: 45, size: 13, ruler), "a word is not broken")
        XCTAssertEqual(try Self.set(["Fold", "Third page"], "en", room: 47.8, size: 13, ruler)?.lines, [["Fold"], ["Third", "page"]])
        XCTAssertEqual(try Self.set(["少し折る"], "ja", room: 44, size: 15, ruler)?.lines, [["少し", "折る"]])
    }

    /// 「下页还有 N 行 · 两指滑动」: at most 21 pt (`.xxxLarge`), 14 pt inside its plate, two lines at no less than 0.85.
    func testTheRowsBelowAreTold() throws {
        let ruler = TitleRuler(try .load()), ui = try TitleFitTests.catalog("Localizable")
        for lang in TitleFitTests.langs { for window in [402.0, 375] {
            let words = ui("grid.more", lang).replacingOccurrences(of: "{n}", with: "9")
            XCTAssertFalse(words.isEmpty)
            XCTAssertLessThanOrEqual(try ruler.lines([.init(text: words, bold: true, size: 21, ui: true)], lang, width: window - 40 - 28 - 2, scale: 0.85), 2, "\(lang) \(Int(window)): \(words)")
        } }
    }
}
