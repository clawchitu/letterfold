import XCTest
@testable import FoldCore

/// Every level's title is shown whole: all the levels, the Christmas card's too, in the four languages, from the smallest text to the
/// largest, on phones 402 and 375 pt wide, with and without button control. Runs on Linux, from the width table (TitleWidths).
final class TitleFitTests: XCTestCase {
    static let langs = ["zh-Hans", "en", "ja", "ko"]
    struct Title { let tag: String, name: String, line: String, restart: Bool }   // restart: 「重新开始」 is in the top bar beside the button footer too
    /// The two or three lines, name and sentence: 15 and 14 pt scaled with `.subheadline`, and no further than `.xLarge` (LongTitle).
    static let sizes: [(tag: String, name: Double, line: Double)] = [("xSmall", 16.0 / 20), ("default", 1), ("xLarge", 22.0 / 20), ("xxxLarge", 22.0 / 20)].map { tag, k in
        func at(_ v: Double) -> Double { (v * k * 3).rounded() / 3 }   // on a pixel, as @ScaledMetric is
        return (tag, at(TopBarFit.manyLines.name), at(TopBarFit.manyLines.line))
    }
    /// Under the bar (LargeTitle): `.title` and `.title2` from the largest size down to `.xxxLarge`, under 375 pt to `.xLarge`. Chinese and Japanese have their own
    /// sizes, scaled as the leading of those styles is (34 and 28 pt by default); the others have the styles themselves.
    static func steps(_ lang: String) -> [(tag: String, name: Double, line: Double)] {
        let own = lang == "zh-Hans" || lang == "ja"
        return zip(["AX5", "AX4", "AX3", "AX2", "AX1", "xxxL", "xL"], own ? [(68, 66), (62, 59), (57, 52), (51, 47), (46, 41), (41, 34), (38, 30)].map { (TopBarFit.large.name * $0 / 34, TopBarFit.large.line * $1 / 28) } : [(58, 56), (53, 50), (48, 44), (43, 39), (38, 34), (34, 28), (31, 24)]).map { ($0, $1.0, $1.1) }
    }
    /// Safe area of the phones, and what stands under the board: nothing, 「翻」 or 「第三页」, the button footer.
    static let phones: [(width: Double, height: Double)] = [(402, 778), (375, 728), (375, 647), (320, 548), (320, 672)]
    static let windows = [402.0, 375, 320]
    static let footers: [(tag: String, height: Double)] = [("plain", 6), ("one button", 84), ("buttons", FooterFit.height + 6)]

    // MARK: the texts, from the app's own catalogs

    static func catalog(_ name: String) throws -> (String, String) -> String {
        var root = URL(fileURLWithPath: #filePath); for _ in 0..<5 { root.deleteLastPathComponent() }
        struct File: Decodable { struct Entry: Decodable { struct Text: Decodable { struct Unit: Decodable { let value: String }; let stringUnit: Unit? }; let localizations: [String: Text]? }; let strings: [String: Entry] }
        let f = try JSONDecoder().decode(File.self, from: Data(contentsOf: root.appendingPathComponent("App/Resources/\(name).xcstrings")))
        return { key, lang in f.strings[key]?.localizations?[lang]?.stringUnit?.value ?? "" }
    }
    static func titles(_ lang: String) throws -> [Title] {
        let level = try catalog("Levels"), ui = try catalog("Localizable")
        var number: [Int: Int] = [:], dark: [Int: Int] = [:]
        return try LevelPack.bundled().levels.map { l in
            let ch = l.chapter ?? 0, name = level("\(l.id).name", lang), line = level("\(l.id).line", lang), whole: String, tag: String
            if l.isOptional { dark[ch, default: 0] += 1; tag = "\(ch)-dark\(dark[ch]!)"; whole = ui("darkHead", lang).replacingOccurrences(of: "{n}", with: "\(dark[ch]!)").replacingOccurrences(of: "{name}", with: name) }
            else { number[ch, default: 0] += 1; tag = "\(ch)-\(number[ch]!)"; whole = ui("level.title", lang).replacingOccurrences(of: "{code}", with: tag).replacingOccurrences(of: "{name}", with: name) }
            XCTAssertFalse(name.isEmpty || line.isEmpty || whole.contains("{"), "\(l.id) \(lang): '\(whole)' '\(line)'")
            return Title(tag: tag, name: whole, line: line, restart: ch >= 3 && l.map[0].count > 8)
        }
    }

    // MARK: the check

    /// How the top bar sets a title, and how far it is shrunk; nil if it has to be cut. A point is left to spare (TopBarFit.twoLines).
    static func set(_ t: Title, _ lang: String, _ size: (tag: String, name: Double, line: Double), window: Double, right: Int, gap: Double, boldText: Bool = false, _ ruler: TitleRuler) throws -> (step: TopBarFit.Step, scale: Double)? {
        let room = TopBarFit.room(window: window, right: right), two = TopBarFit.Step.two.smallest(window: window)
        let run = [TitleRuler.Piece(text: t.name + " ", bold: true, size: size.name), .init(text: t.line, bold: boldText, size: size.line)]
        let step = try { () throws -> TopBarFit.Step in
            let beside = try ruler.lines(run, lang, width: room - gap - 1, scale: two) <= 2, across = try ruler.lines(run, lang, width: room - 1, scale: two) <= 2
            return TopBarFit.step(gap: gap > 0) { $0 ? beside : across }
        }()
        let width = room - (step == .twoBesideGap ? gap : 0) - 1
        for k in stride(from: 1.0, through: step.smallest(window: window) - 1e-9, by: -0.01) {
            let n = try ruler.lines(run, lang, width: width, scale: k), tall = max(ruler.lineHeight(lang, bold: true, size.name * k), ruler.lineHeight(lang, bold: boldText, size.line * k))
            if n <= step.lines, Double(n) * tall <= TopBarFit.height { return (step, k) }
        }
        return nil
    }
    /// The title under the bar: its height in one text size, 20 pt from either edge, with `spare` pt left over.
    static func height(_ t: Title, _ lang: String, _ s: (tag: String, name: Double, line: Double), window: Double, spare: Double = 4, _ ruler: TitleRuler) throws -> Double {
        let name = try ruler.lines([.init(text: t.name, bold: true, size: s.name)], lang, width: window - 2 * TopBarFit.largeEdge - spare, spaces: spare > 0)
        let line = try ruler.lines([.init(text: t.line, bold: false, size: s.line, tight: TopBarFit.large.line)], lang, width: window - 2 * TopBarFit.largeEdge - spare, spaces: spare > 0)
        return Double(name) * ruler.lineHeight(lang, bold: true, s.name).rounded(.up) + TopBarFit.largeSpacing + Double(line) * ruler.lineHeight(lang, bold: false, s.line).rounded(.up) + TopBarFit.largeBelow
    }
    /// Everything wrong with one title, anywhere.
    static func faults(_ t: Title, _ lang: String, _ ruler: TitleRuler) throws -> [String] {
        var out: [String] = []
        for window in windows { for buttons in [false, true] {
            // 「重新开始」, 「?」; with button control 「走」, and 「重新开始」 only where the footer is full
            let right = buttons && t.restart ? 3 : 2, at = "\(t.tag) \(lang) \(Int(window)) pt\(buttons ? ", button control" : "")"
            for size in sizes {
                guard let (_, scale) = try set(t, lang, size, window: window, right: right, gap: buttons ? 0 : TopBarFit.gap, ruler) else { out.append("\(at), \(size.tag): cut"); continue }
                if size.tag == "default", scale * size.line < (window < 375 ? 6.5 : 10) { out.append("\(at): the sentence at \((scale * size.line * 10).rounded() / 10) pt, too small") }
            }
        } }
        for p in phones { for f in footers {
            let half = (p.height - TopBarFit.height - f.height) / 2, last = steps(lang)[p.width < 375 ? 6 : 5], tall = try height(t, lang, last, window: p.width, ruler)
            if tall > half { out.append("\(t.tag) \(lang) \(Int(p.width)) × \(Int(p.height)), \(f.tag): \(Int(tall)) pt tall at \(last.tag), more than half (\(Int(half)))") }
        } }
        return out
    }

    func testEveryTitleIsWhole() throws {
        let ruler = TitleRuler(try .load())
        var smallest: [Double: (Double, String)] = [:]
        for lang in Self.langs {
            let all = try Self.titles(lang)
            XCTAssertGreaterThanOrEqual(all.count, 120)
            for bold in [true, false] { XCTAssertEqual(try TitleWidths.load().faces["\(lang) \(bold ? "bold" : "regular")"]?.font, TitleWidths.font(lang, bold: bold), "\(lang): the table is of another font than the titles have; tools/measure-titles.sh") }
            for t in all {
                do { for f in try Self.faults(t, lang, ruler) { XCTFail(f) } } catch { XCTFail("\(t.tag) \(lang): \(error)"); continue }
                for window in Self.windows { for buttons in [false, true] { for size in Self.sizes {
                    if let (step, k) = try Self.set(t, lang, size, window: window, right: buttons && t.restart ? 3 : 2, gap: buttons ? 0 : TopBarFit.gap, ruler), k * size.line < smallest[window]?.0 ?? 99 {
                        smallest[window] = (k * size.line, "\(t.tag) \(lang), \(size.tag), \(buttons ? "button control" : "plain"), \(step)")
                    }
                } } }
            }
        }
        for (window, s) in smallest.sorted(by: { $0.key > $1.key }) { print("smallest sentence at \(Int(window)) pt wide: \((s.0 * 10).rounded() / 10) pt, \(s.1)") }
    }

    /// Under the system's Bold Text the sentence is in the bold face: whole all the same.
    func testEveryTitleIsWholeInBoldText() throws {
        let ruler = TitleRuler(try .load())
        for lang in Self.langs { for t in try Self.titles(lang) { for window in Self.windows { for buttons in [false, true] { for size in Self.sizes.dropLast() {
            if try Self.set(t, lang, size, window: window, right: buttons && t.restart ? 3 : 2, gap: buttons ? 0 : TopBarFit.gap, boldText: true, ruler) == nil { XCTFail("\(t.tag) \(lang) \(Int(window)) pt\(buttons ? ", button control" : ""), \(size.tag): cut") }
        } } } } }
    }

    /// The Christmas card has its own top (CardLevel): the name on one line at no less than half its size, the sentence under it, at most
    /// `.accessibility2`, on as many lines as it takes (fixedSize): it must leave the card half of the screen.
    func testTheChristmasCardsTitlesAreWhole() throws {
        let ruler = TitleRuler(try .load()), text = try Self.catalog("Xmas"), n = try LevelPack.xmas().levels.count
        XCTAssertGreaterThan(n, 0)
        for lang in Self.langs { for i in 1...n { for (window, height) in Self.phones {
            let name = text("xmas.\(i).name", lang), line = text("xmas.\(i).line", lang), at = "xmas \(i) \(lang) \(Int(window))"
            XCTAssertFalse(name.isEmpty || line.isEmpty, at)
            // 19 pt with `.headline` at `.accessibility1`, before the count beside it (layoutPriority); two buttons on either side
            let size = lang == "zh-Hans" || lang == "ja" ? 34.5 : 33
            XCTAssertEqual(try ruler.lines([.init(text: name, bold: true, size: size)], lang, width: window - 16 - 4 * 44 - 32 - 9, scale: window < 375 ? 0.35 : 0.5), 1, "\(at): '\(name)' is cut")
            let tall = Double(try ruler.lines([.init(text: line, bold: false, size: 38.4)], lang, width: window - 48)) * (ruler.lineHeight(lang, bold: false, 38.4) + 3)
            if window >= 375 { XCTAssertLessThan(48 + tall, height / 2, "\(at): the sentence takes \(Int(tall)) pt") }
        } } }
    }

    /// The check does see a title that is too long, whichever way, and a letter nobody has measured.
    func testALongerSentenceIsCaught() throws {
        let ruler = TitleRuler(try .load())
        for lang in Self.langs {
            let t = try XCTUnwrap(try Self.titles(lang).first { $0.tag == "19-6" })
            XCTAssertEqual(try Self.faults(t, lang, ruler), [])
            let long = try Self.faults(Title(tag: t.tag, name: t.name, line: t.line + t.line + t.line, restart: t.restart), lang, ruler)
            XCTAssertTrue(long.contains { $0.hasSuffix("default: cut") }, "\(lang): \(long)"); XCTAssertTrue(long.contains { $0.contains("more than half") }, "\(lang): \(long)")
        }
        XCTAssertThrowsError(try Self.faults(Title(tag: "", name: "1", line: "🜁", restart: false), "en", ruler)) { XCTAssertTrue("\($0)".contains("tools/measure-titles.sh")) }
    }
}
