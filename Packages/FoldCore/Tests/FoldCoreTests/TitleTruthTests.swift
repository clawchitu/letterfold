#if canImport(AppKit)
import AppKit
import SwiftUI
import XCTest
@testable import FoldCore

/// On a Mac: the width table is what the fonts measure, and what TitleFitTests works out from it is what SwiftUI does.
/// LF_MEASURE_TITLES=1 (tools/measure-titles.sh) writes the table anew.
@MainActor final class TitleTruthTests: XCTestCase {
    static let sizes: [Double] = [8, 9, 10, 11, 12, 13, 14, 15, 17, 19, 21, 24, 28, 34, 44, 58]

    static func measured() -> TitleWidths {
        func wide(_ s: String, _ f: CTFont) -> Double { CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: f])), nil, nil, nil) }
        func stretch(_ r: ClosedRange<UInt32>) -> [Unicode.Scalar] { r.compactMap(Unicode.Scalar.init) }
        let latin = stretch(0x20...0x7E) + stretch(0xA1...0xFF).filter { $0.value != 0xAD } + Array("–—‘’“”…".unicodeScalars)
        let common = latin + stretch(0x3001...0x3011) + stretch(0x3041...0x3096) + stretch(0x30A1...0x30FC) + stretch(0xFF01...0xFF5E)
        var faces: [String: TitleWidths.Face] = [:]
        for lang in TitleFitTests.langs + ["ui"] { for bold in [true, false] {
            func font(_ size: Double) -> CTFont { lang == "ui" ? NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular) as CTFont : TopBarFit.font(lang, bold: bold, size: size) }
            let fonts = sizes.map(font)
            // a space alone at a line's end is still counted by CoreText; the ideographs are those of ISO 10646's first block, Hangul all of it
            let chars = common + (lang == "ui" ? Array("→⇋≥⫽〜".unicodeScalars) : []) + (lang == "ko" || lang == "ui" ? stretch(0xAC00...0xD7A3) : []) + (lang == "ko" || lang == "en" ? [] : stretch(0x4E00...0x9FFF))
            var groups: [[Double]: String] = [:], last: [[Double]: UInt32] = [:]
            for c in Set(chars).sorted(by: { $0.value < $1.value }) {
                let w = zip(sizes, fonts).map { (wide(String(c), $1) / $0 * 1000).rounded() }
                if let l = last[w], l + 1 == c.value { groups[w]!.unicodeScalars.removeLast(); groups[w]!.unicodeScalars.append(c) } else { groups[w, default: ""].unicodeScalars.append(c); groups[w]!.unicodeScalars.append(c) }
                last[w] = c.value
            }
            var pairs: [String: Double] = [:]
            let f = font(14), alone = Dictionary(uniqueKeysWithValues: latin.map { ($0, wide(String($0), f)) })
            for a in latin { for b in latin { let s = String(Character(a)) + String(Character(b)); let d = ((wide(s, f) - alone[a]! - alone[b]!) / 14 * 1000).rounded(); if abs(d) >= 2 { pairs[s] = d } } }
            faces["\(lang) \(bold ? "bold" : "regular")"] = .init(font: lang == "ui" ? "system \(FooterFit.weight(boldText: bold))" : TitleWidths.font(lang, bold: bold), versions: versions(font(14)), groups: groups.map { .init(chars: $0.value, width: $0.key) }.sorted { $0.chars < $1.chars }, pairs: pairs, line: fonts.map { (Double(CTFontGetAscent($0) + CTFontGetDescent($0)) * 100).rounded() / 100 })
        } }
        return TitleWidths(sizes: sizes, faces: faces)
    }

    /// The fonts CoreText sets Latin, kana, Han and Hangul in, with their versions.
    private static func versions(_ f: CTFont) -> [String] {
        let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(NSAttributedString(string: "Aあ中가", attributes: [.font: f]))) as! [CTRun]
        return Set(runs.map { r in
            let g = (CTRunGetAttributes(r) as NSDictionary)[kCTFontAttributeName] as! CTFont
            return "\(CTFontCopyPostScriptName(g)) \(CTFontCopyName(g, kCTFontVersionNameKey).map { $0 as String } ?? "?")"
        }).sorted()
    }

    /// Held to the letter where this Mac has the versions of the fonts the table was measured from. Where it has others, what differs is
    /// told (the test counts as skipped) and proves nothing.
    func testTheTableIsWhatTheFontsMeasure() throws {
        let now = Self.measured()
        if ProcessInfo.processInfo.environment["LF_MEASURE_TITLES"] == "1" {
            let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            try e.encode(now).write(to: TitleWidths.url)
        }
        let kept = try TitleWidths.load()
        XCTAssertEqual(kept.sizes, now.sizes)
        // a Mac's fonts may differ by a hair from one system to the next: half a hundredth of the size
        var others: [String] = []
        for (name, f) in now.faces.sorted(by: { $0.key < $1.key }) {
            guard let k = kept.faces[name] else { XCTFail(name); continue }
            XCTAssertEqual(k.font, f.font)
            let a = TitleRuler.unpack(k.groups), b = TitleRuler.unpack(f.groups)
            let off = b.filter { c, w in a[c].map { zip($0, w).contains { abs($0 - $1) > 5 } } ?? true }.keys.sorted()
            let pairs = Set(k.pairs.keys).union(f.pairs.keys).filter { abs((k.pairs[$0] ?? 0) - (f.pairs[$0] ?? 0)) > 5 }.sorted()
            let line = zip(k.line, f.line).allSatisfy { abs($0 - $1) < 0.3 }
            if k.versions != f.versions {
                others.append("\(name): \(f.versions.joined(separator: ", ")), the table's \(k.versions.joined(separator: ", ")); \(off.count) characters differ \(String(off.prefix(20))), \(pairs.count) pairs \(pairs.prefix(30).joined(separator: " ")), the lines' height \(line ? "does not" : "does")")
                continue
            }
            XCTAssertTrue(off.isEmpty, "\(name): \(off.count) characters are not as this Mac's fonts have them: \(String(off.prefix(20))); if the system's fonts have changed, tools/measure-titles.sh")
            XCTAssertTrue(pairs.isEmpty, "\(name): \(pairs.count) pairs: \(pairs.prefix(20))")
            XCTAssertTrue(line, "\(name): the lines' height")
        }
        if !others.isEmpty { throw XCTSkip("other versions of the fonts than the table's | " + others.joined(separator: " | ")) }
    }

    /// The footer's words: the row the app sets (its own measure) is the row worked out from the table.
    func testTheFootersWordsAreTheTables() throws {
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs { for (row, words) in try FooterFitTests.rows(lang) { for window in [402.0, 375] { for size in [12.0, 13, 15] {
            let room = FooterFit.room(window, count: words.count)
            let app = FooterFit.set(words, lang: lang, room: room, size: size) { ($0 as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: $1)]).width }
            let told = try FooterFitTests.set(words, lang, room: room, size: size, ruler)
            XCTAssertEqual(app?.lines, told?.lines, "\(row) \(lang) \(Int(window)) \(size)"); XCTAssertEqual(app?.size ?? 0, told?.size ?? 0, accuracy: 0.5, "\(row) \(lang) \(Int(window)) \(size)")
        } } } }
    }

    /// The rule line: broken as the table says, no line of it wider than its room, and no taller than reckoned.
    func testTheRuleLinesAreTheTables() throws {
        _ = NSApplication.shared
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs { for (key, text) in try ToastFitTests.lines(lang) { for (size, width) in [(16.0, 295.0), (13, 143), (13, 335), (10.4, 280), (33, 335)] {
            let at = "\(key) \(lang) \(size) in \(Int(width))", app = ToastFit.broken(text, lang: lang, size: size, width: width, boldText: false)
            let told = try [-2.5, 0, 2.5].map { try ToastFitTests.count(text, lang, size, width + $0, ruler) }
            if !told.contains(app?.count) { XCTFail("\(at): \(app?.count ?? 0) lines, the table says \(told)") }
            guard let app else { continue }
            func bare(_ s: String) -> String { s.filter { !$0.isWhitespace } }
            XCTAssertEqual(bare(app.joined()), bare(text), at)
            for l in app { XCTAssertLessThanOrEqual((l as NSString).size(withAttributes: [.font: ToastFit.font(size, boldText: false)]).width, width, "\(at): \(l)") }
        } } }
        for (lang, text) in [("zh-Hans", "先把书合上"), ("en", "Shut the big page"), ("ja", "本を閉じてから"), ("ko", "책을 접어요")] { for bold in [false, true] {
            for size in ToastFitTests.texts.flatMap({ [$0.callout, $0.footnote, $0.footnote * 0.9, $0.footnote * 0.8] }) + ToastFit.steps { for n in [1, 3] {
                let seen = Seen(), view = Text(Array(repeating: text, count: n).joined(separator: "\n")).font(Font(ToastFit.font(size, boldText: bold))).fixedSize().onGeometryChange(for: Double.self) { $0.size.height } action: { seen.height = $0 }
                _ = ImageRenderer(content: view.environment(\.locale, Locale(identifier: lang))).cgImage
                XCTAssertGreaterThan(seen.height, 0); XCTAssertLessThanOrEqual(seen.height, Double(n) * ToastFit.line(size), "\(lang) \(size) × \(n)")
            } }
        } }
    }

    private final class Seen { var cut: Bool?, lines = 0, height = 0.0 }
    /// What SwiftUI does with the two or three lines (LongTitle) in `width` × 48 pt.
    private func shown(_ t: TitleFitTests.Title, _ lang: String, _ size: (tag: String, name: Double, line: Double), _ step: TopBarFit.Step, width: Double, window: Double) -> Seen {
        let seen = Seen()
        var a = AttributedString(t.name + " "), b = Self.tight(t.line, lang, size.line)
        a.font = Font(TopBarFit.font(lang, bold: true, size: size.name)); b.font = Font(TopBarFit.font(lang, bold: false, size: size.line))
        let text = Text(a + b).multilineTextAlignment(.center).lineLimit(step.lines).minimumScaleFactor(step.smallest(window: window))
            .overlayPreferenceValue(Text.LayoutKey.self) { ls in
                let _ = { seen.cut = ls.contains { $0.layout.isTruncated }; seen.lines = ls.map(\.layout.count).max() ?? 0 }()
                Color.clear
            }
        _ = ImageRenderer(content: text.frame(width: width, height: TopBarFit.height).environment(\.locale, Locale(identifier: lang))).cgImage
        return seen
    }
    private static func tight(_ s: String, _ lang: String, _ size: Double) -> AttributedString {   // L10n.tight
        var a = AttributedString(s); guard lang == "zh-Hans" else { return a }
        var i = a.characters.startIndex
        while i < a.characters.endIndex { let n = a.characters.index(after: i); if "，、；：。".contains(a.characters[i]), n < a.characters.endIndex { a[i..<n].kern = -size * 0.42 }; i = n }
        return a
    }

    /// In the bar: the step the app takes (CoreText) is the one worked out from the table, and SwiftUI shows it whole.
    func testSwiftUIShowsWhatTheTableSays() throws {
        _ = NSApplication.shared
        let ruler = TitleRuler(try .load())
        var n = 0
        for lang in TitleFitTests.langs { for t in try TitleFitTests.titles(lang) { for size in TitleFitTests.sizes.dropLast() { for window in TitleFitTests.windows { for (right, gap) in [(2, TopBarFit.gap), (2, 0), (3, 0)] {
            let room = TopBarFit.room(window: window, right: right), at = "\(t.tag) \(lang) \(size.tag) \(Int(window)) \(right) \(Int(gap))"
            let step = TopBarFit.step(gap: gap > 0) { TopBarFit.twoLines(name: t.name, size: size.name, line: t.line, lineSize: size.line, lang: lang, width: room - ($0 ? gap : 0)) }
            let told = try TitleFitTests.set(t, lang, size, window: window, right: right, gap: gap, ruler), seen = shown(t, lang, size, step, width: room - (step == .twoBesideGap ? gap : 0), window: window)
            n += 1
            guard let isCut = seen.cut else { XCTFail("\(at): SwiftUI has not laid it out"); continue }
            // where it is a matter of a few points, either
            let near = try [-2.5, 2.5].map { try TitleFitTests.set(t, lang, size, window: window + $0, right: right, gap: gap, ruler)?.step }
            if let told, told.step != step, !near.contains(step) { XCTFail("\(at): the app takes \(step), the table says \(told.step)") }
            if isCut ? told != nil : told == nil && near.allSatisfy({ $0 == nil }) { XCTFail("\(at): SwiftUI \(isCut ? "cuts it" : "shows it whole"), the table says \(told.map { "\($0)" } ?? "cut")") }
        } } } } }
        XCTAssertGreaterThan(n, 12000)
    }

    /// Under the bar: the heights.
    func testSwiftUIIsAsTallAsTheTableSays() throws {
        _ = NSApplication.shared
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs { for t in try TitleFitTests.titles(lang) { for s in TitleFitTests.steps(lang) { for window in TitleFitTests.windows {
            let seen = Seen()
            let view = VStack(alignment: .leading, spacing: TopBarFit.largeSpacing) {
                Text(t.name).font(Font(TopBarFit.font(lang, bold: true, size: s.name))); Text(Self.tight(t.line, lang, TopBarFit.large.line)).font(Font(TopBarFit.font(lang, bold: false, size: s.line)))
            }.fixedSize(horizontal: false, vertical: true).onGeometryChange(for: Double.self) { $0.size.height } action: { seen.height = $0 }
            _ = ImageRenderer(content: view.frame(width: window - 2 * TopBarFit.largeEdge).environment(\.locale, Locale(identifier: lang))).cgImage
            let most = try TitleFitTests.height(t, lang, s, window: window, ruler) - TopBarFit.largeBelow, least = try TitleFitTests.height(t, lang, s, window: window, spare: -4, ruler) - TopBarFit.largeBelow
            XCTAssertGreaterThan(seen.height, 0)
            // (a line fewer is no harm: Japanese marks at a line's end are drawn narrower than the table has them)
            if seen.height > most + 8 || seen.height < least - s.line * 1.2 - 8 { XCTFail("\(t.tag) \(lang) \(s.tag) \(Int(window)): \(seen.height) pt, the table says \(least) to \(most)") }
        } } } }
    }
}
#endif
