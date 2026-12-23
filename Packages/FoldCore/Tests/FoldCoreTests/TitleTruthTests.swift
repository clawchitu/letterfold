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
            let chars = common + (lang == "ko" || lang == "ui" ? stretch(0xAC00...0xD7A3) : []) + (lang == "ko" || lang == "en" ? [] : stretch(0x4E00...0x9FFF))
            var groups: [[Double]: String] = [:], last: [[Double]: UInt32] = [:]
            for c in Set(chars).sorted(by: { $0.value < $1.value }) {
                let w = zip(sizes, fonts).map { (wide(String(c), $1) / $0 * 1000).rounded() }
                if let l = last[w], l + 1 == c.value { groups[w]!.unicodeScalars.removeLast(); groups[w]!.unicodeScalars.append(c) } else { groups[w, default: ""].unicodeScalars.append(c); groups[w]!.unicodeScalars.append(c) }
                last[w] = c.value
            }
            var pairs: [String: Double] = [:]
            let f = font(14), alone = Dictionary(uniqueKeysWithValues: latin.map { ($0, wide(String($0), f)) })
            for a in latin { for b in latin { let s = String(Character(a)) + String(Character(b)); let d = ((wide(s, f) - alone[a]! - alone[b]!) / 14 * 1000).rounded(); if abs(d) >= 2 { pairs[s] = d } } }
            faces["\(lang) \(bold ? "bold" : "regular")"] = .init(groups: groups.map { .init(chars: $0.value, width: $0.key) }.sorted { $0.chars < $1.chars }, pairs: pairs, line: fonts.map { (Double(CTFontGetAscent($0) + CTFontGetDescent($0)) * 100).rounded() / 100 })
        } }
        return TitleWidths(sizes: sizes, faces: faces)
    }

    func testTheTableIsWhatTheFontsMeasure() throws {
        let now = Self.measured()
        if ProcessInfo.processInfo.environment["LF_MEASURE_TITLES"] == "1" {
            let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            try e.encode(now).write(to: TitleWidths.url)
        }
        let kept = try TitleWidths.load()
        XCTAssertEqual(kept.sizes, now.sizes)
        for (name, f) in now.faces { XCTAssertTrue(kept.faces[name] == f, "\(name): not what this Mac's fonts measure; if the system's fonts have changed, tools/measure-titles.sh") }
    }

    /// The footer's words: the row the app sets (its own measure) is the row worked out from the table.
    func testTheFootersWordsAreTheTables() throws {
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs { for (row, words) in try FooterFitTests.rows(lang) { for window in [402.0, 375] { for size in [12.0, 13, 15] {
            let room = FooterFit.room(window, count: words.count)
            let app = FooterFit.set(words, lang: lang, room: room, size: size, tallest: 15.75) { ($0 as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: $1)]).width }
            let told = try FooterFitTests.set(words, lang, room: room, size: size, ruler)
            XCTAssertEqual(app?.lines, told?.lines, "\(row) \(lang) \(Int(window)) \(size)"); XCTAssertEqual(app?.size ?? 0, told?.size ?? 0, accuracy: 0.5, "\(row) \(lang) \(Int(window)) \(size)")
        } } } }
    }

    private final class Seen { var cut: Bool?, lines = 0, height = 0.0 }
    /// What SwiftUI does with the two or three lines (LongTitle) in `width` × 48 pt.
    private func shown(_ t: TitleFitTests.Title, _ lang: String, _ size: (tag: String, name: Double, line: Double), _ step: TopBarFit.Step, width: Double) -> Seen {
        let seen = Seen()
        var a = AttributedString(t.name + " "), b = Self.tight(t.line, lang, size.line)
        a.font = Font(TopBarFit.font(lang, bold: true, size: size.name)); b.font = Font(TopBarFit.font(lang, bold: false, size: size.line))
        let text = Text(a + b).multilineTextAlignment(.center).lineLimit(step.lines).minimumScaleFactor(step.smallest)
            .overlayPreferenceValue(Text.LayoutKey.self) { ls in
                let _ = { seen.cut = ls.contains { $0.layout.isTruncated }; seen.lines = ls.map(\.layout.count).max() ?? 0 }()
                Color.clear
            }
        _ = ImageRenderer(content: text.frame(width: width, height: 48).environment(\.locale, Locale(identifier: lang))).cgImage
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
        for lang in TitleFitTests.langs { for t in try TitleFitTests.titles(lang) { for size in TitleFitTests.sizes.dropLast() { for window in [402.0, 375] { for (buttons, gap) in [(3, 48.0), (3, 0), (4, 0)] {
            let room = TitleFitTests.room(window, buttons: buttons), at = "\(t.tag) \(lang) \(size.tag) \(Int(window)) \(buttons) \(Int(gap))"
            let step = TopBarFit.step(gap: gap > 0) { TopBarFit.twoLines(name: t.name, size: size.name, line: t.line, lineSize: size.line, lang: lang, width: room - ($0 ? gap : 0)) }
            let told = try TitleFitTests.set(t, lang, size, room: room, gap: gap, ruler), seen = shown(t, lang, size, step, width: room - (step == .twoBesideGap ? gap : 0))
            n += 1
            // where it is a matter of a few points, either
            let near = try [-2.5, 2.5].map { try TitleFitTests.set(t, lang, size, room: room + $0, gap: gap, ruler)?.step }
            if let told, told.step != step, !near.contains(step) { XCTFail("\(at): the app takes \(step), the table says \(told.step)") }
            if seen.cut == true ? told != nil : told == nil && near.allSatisfy({ $0 == nil }) { XCTFail("\(at): SwiftUI \(seen.cut == true ? "cuts it" : "shows it whole"), the table says \(told.map { "\($0)" } ?? "cut")") }
        } } } } }
        XCTAssertGreaterThan(n, 8000)
    }

    /// Under the bar: the heights.
    func testSwiftUIIsAsTallAsTheTableSays() throws {
        _ = NSApplication.shared
        let ruler = TitleRuler(try .load())
        for lang in TitleFitTests.langs { for t in try TitleFitTests.titles(lang) { for s in TitleFitTests.steps(lang) { for window in [402.0, 375] {
            let seen = Seen()
            let view = VStack(alignment: .leading, spacing: 4) {
                Text(t.name).font(Font(TopBarFit.font(lang, bold: true, size: s.name))); Text(Self.tight(t.line, lang, 24)).font(Font(TopBarFit.font(lang, bold: false, size: s.line)))
            }.fixedSize(horizontal: false, vertical: true).onGeometryChange(for: Double.self) { $0.size.height } action: { seen.height = $0 }
            _ = ImageRenderer(content: view.frame(width: window - 40).environment(\.locale, Locale(identifier: lang))).cgImage
            let most = try TitleFitTests.height(t, lang, s, window: window, ruler) - 8, least = try TitleFitTests.height(t, lang, s, window: window, spare: -2, ruler) - 8
            // (a line fewer is no harm: Japanese marks at a line's end are drawn narrower than the table has them)
            if seen.height > most + 8 || seen.height < least - s.line * 1.2 - 8 { XCTFail("\(t.tag) \(lang) \(s.tag) \(Int(window)): \(seen.height) pt, the table says \(least) to \(most)") }
        } } } }
    }
}
#endif
