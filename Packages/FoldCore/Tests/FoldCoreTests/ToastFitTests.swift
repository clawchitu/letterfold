import XCTest
@testable import FoldCore

/// The rule line is whole and inside the safe area wherever the book leaves it no paper, in every language and text size. On Linux, from the
/// width table (TitleWidths).
final class ToastFitTests: XCTestCase {
    /// `.callout` and `.footnote`.
    static let texts: [(tag: String, callout: Double, footnote: Double)] = [("default", 16, 13), ("xLarge", 18, 15), ("xxxLarge", 22, 19), ("AX1", 26, 23), ("AX5", 51, 44)]

    /// All that LevelScreen's ToastBand is given: deaths, refusals, what ch. 12 says of the two creases, the guide's steps, first hints. (A level's
    /// whole solution, up to a thousand letters, is another matter: it covers the board whatever is done.)
    static func lines(_ lang: String) throws -> [(key: String, text: String)] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Resources")
        func keys(_ name: String) throws -> [String] { try XCTUnwrap((JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent("\(name).xcstrings"))) as? [String: Any])?["strings"] as? [String: Any]).keys.sorted() }
        let ui = try TitleFitTests.catalog("Localizable"), level = try TitleFitTests.catalog("Levels"), all = try keys("Localizable")
        let why = all.filter { $0.hasPrefix("why.") }.map { ui($0, lang) }.max { $0.count < $1.count } ?? ""
        let said = all.filter { k in ["no.", "tri.on", "tri.blocked", "tri.covered", "tri.walk", "guide.", "rolled", "fell", "crushed", "melted"].contains { k.hasPrefix($0) } || ["coveredKeys", "herOff", "herGlue", "herBrake", "rollHeld", "carried", "cantReachWhy", "skip.letterWaits", "lv.lockedToast", "dark.lockedToast", "ch.lockedToast", "ch.soon", "xmas.crease", "xmas.noWay"].contains(k) }
        let out = said.map { ($0, ui($0, lang)) } + (try keys("Levels")).filter { $0.hasSuffix(".hint1") }.map { ($0, level($0, lang)) }
        return out.filter { !$0.1.isEmpty }.map { k, t in (k, t.replacingOccurrences(of: "{why}", with: why).replacingOccurrences(of: "\\{[a-z]+\\}", with: "12", options: .regularExpression)) }
    }
    static func count(_ text: String, _ lang: String, _ size: Double, _ width: Double, _ ruler: TitleRuler) throws -> Int? {
        if width < size { return nil }
        // a word longer than the line would be broken (Chinese and Japanese break anywhere; what Latin they hold is short)
        if lang == "en" || lang == "ko" { for w in text.split(separator: " ") where try ruler.width(.init(text: String(w), bold: false, size: size, ui: true), lang) > width - 1 { return nil } }
        return try ruler.lines([.init(text: text, bold: false, size: size, ui: true)], lang, width: width - 1)
    }
    static func spot(_ text: String, _ lang: String, _ t: (tag: String, callout: Double, footnote: Double), window: Double, right: Int, title: Double, above: Double = 0, below: Double = 0, height: Double = 300, _ ruler: TitleRuler) throws -> ToastFit.Spot {
        let side = TopBarFit.margin + TopBarFit.button + TopBarFit.spacing
        return try ToastFit.spot(above: above, below: below, height: height, title: title, width: window, bar: (side, TopBarFit.sides(right: right) - side), ribbon: nil, callout: t.callout, footnote: t.footnote) { try count(text, lang, $0, $1, ruler) }
    }

    /// The longest deaths and refusals, and the longest hints.
    static func longest(_ lang: String) throws -> [(key: String, text: String)] {
        let all = try lines(lang)
        return [false, true].flatMap { hint in all.filter { $0.key.hasSuffix(".hint1") == hint }.sorted { ($1.text.count, $0.key) < ($0.text.count, $1.key) }.prefix(12) }
    }

    /// The board up against the title, no paper anywhere: the worst there is. What is said of a step or a death at the usual size
    /// comes down over the squares by a line at most; the longest hints by a square or so.
    func testEveryLineIsWholeWithNoPaperLeft() throws {
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs {
            let titles = try TitleFitTests.titles(lang), lines = try Self.longest(lang)
            XCTAssertEqual(lines.count, 24, lang)
            for window in TitleFitTests.windows {
                // the lowest of all the levels' titles, at the smallest size it may be stepped down to
                let low = try titles.map { try TitleFitTests.height($0, lang, TitleFitTests.steps(lang)[window < 375 ? 6 : 5], window: window, ruler) }.min()!
                for t in Self.texts {
                    let title = t.tag.hasPrefix("AX") ? low : 0, at = "\(lang) \(Int(window)) \(t.tag)"
                    var over = 0, worst = 0.0, names: [String] = []
                    for (key, text) in lines {
                        let s = try Self.spot(text, lang, t, window: window, right: 3, title: title, ruler)
                        XCTAssertGreaterThanOrEqual(s.top, -(title + TopBarFit.height), "\(at) \(key): out of the safe area")
                        XCTAssertGreaterThanOrEqual(s.size, 10.3, "\(at) \(key)")
                        if s.place != .squares { XCTAssertLessThanOrEqual(s.top + s.height, -4, "\(at) \(key)"); continue }
                        if !key.hasSuffix(".hint1") { names.append("\(key):\(Int(s.top + s.height))") }; over += 1; worst = max(worst, s.top + s.height)
                        if window >= 375, t.tag == "default" { XCTAssertLessThan(s.top + s.height, key.hasSuffix(".hint1") ? 70 : 17, "\(at) \(key)") }
                    }
                    if over > 0 { print("over the squares: \(at): \(over) of \(lines.count) lines, down to \(Int(worst)) pt; \(names.sorted().joined(separator: " "))") }
                }
            }
        }
    }

    /// The order: beside the squares, then over the title, between the bar's buttons, over the bar, smaller, and only then over the squares.
    func testTheOrder() {
        func spot(_ above: Double, _ below: Double, title: Double = 0, ribbon: ClosedRange<Double>? = nil, rows: @escaping (Double, Double) -> Int?) -> ToastFit.Spot {
            ToastFit.spot(above: above, below: below, height: 600, title: title, width: 400, bar: (56, 152), ribbon: ribbon, callout: 16, footnote: 13, lines: rows)
        }
        XCTAssertEqual(spot(40, 100) { _, _ in 1 }.place, .below); XCTAssertEqual(spot(100, 40) { _, _ in 1 }.top, 30)
        XCTAssertEqual(spot(100, 40, ribbon: 20...90) { _, _ in 1 }.left, 50, "clear of the ribbon")
        XCTAssertEqual(spot(100, 40) { s, _ in s > 15 ? 4 : 2 }.size, 13, "smaller before the title")
        XCTAssertEqual(spot(4, 4, title: 100) { _, _ in 2 }.place, .title); XCTAssertEqual(spot(4, 4) { _, _ in 1 }.place, .bar)
        let wide = spot(4, 4) { _, w in w < 200 ? 3 : 2 }; XCTAssertEqual(wide.place, .across); XCTAssertEqual(wide.top, -44)
        XCTAssertEqual(spot(4, 4) { s, w in w > 200 && s < 12 ? 2 : 3 }.size, 13 * 0.9, accuracy: 0.01)
        let last = spot(4, 4) { _, _ in 5 }; XCTAssertEqual(last.place, .squares); XCTAssertEqual(last.top, -48)
    }
}
