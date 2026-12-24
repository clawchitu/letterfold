import Foundation
@testable import FoldCore

/// How wide the title's letters are, as a Mac measured them (Fixtures/title-widths.json), and where a line of it may break: enough to tell
/// on Linux, which has none of the fonts, how many lines a title takes. TitleFitTests holds both to what the fonts and SwiftUI do.
struct TitleWidths: Codable, Equatable {
    struct Face: Codable, Equatable {
        /// Characters of one width: first and last of each stretch of code points, and the width in thousandths of the size, at each of `sizes`.
        struct Group: Codable, Equatable { var chars: String, width: [Double] }
        /// The font measured, as TopBarFit.face names it.
        var font: String
        /// The fonts it came to on the Mac that measured it (Han and Hangul have their own), each with its version.
        var versions: [String]
        var groups: [Group]
        /// What two letters side by side add, in thousandths of the size.
        var pairs: [String: Double]
        /// The height of a line, at each of `sizes`.
        var line: [Double]
    }
    var sizes: [Double]
    /// "en bold", "en regular", …; "ui regular" and "ui bold" are the system's own face, one for all languages.
    var faces: [String: Face]

    struct Missing: Error, CustomStringConvertible {
        let char: Character, face: String
        var description: String { "'\(char)' is not in the width table (\(face)): on a Mac, run tools/measure-titles.sh and commit what it writes" }
    }
    /// TopBarFit.face in words.
    static func font(_ lang: String, bold: Bool) -> String { let f = TopBarFit.face(lang, bold: bold); return "\(f.name ?? "system serif") \(f.weight)" }
    static var url: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/title-widths.json") }
    static func load() throws -> TitleWidths { try JSONDecoder().decode(TitleWidths.self, from: Data(contentsOf: url)) }
}

/// The table, unpacked.
final class TitleRuler {
    struct Piece {
        let text: String, bold: Bool, size: Double
        /// The size the space after a Chinese mark is taken in for (L10n.tight), where it does not follow the letters'.
        var tight: Double?
        /// In the system's own face, not the titles'.
        var ui = false
        func face(_ lang: String) -> String { "\(ui ? "ui" : lang) \(bold ? "bold" : "regular")" }
    }
    private struct Face { var width: [Character: [Double]] = [:], pairs: [String: Double] = [:], line: [Double] = [] }
    private let sizes: [Double], faces: [String: Face]
    init(_ t: TitleWidths) {
        sizes = t.sizes
        faces = t.faces.mapValues { f in
            var out = Face(pairs: f.pairs, line: f.line)
            out.width = Self.unpack(f.groups)
            return out
        }
    }
    static func unpack(_ groups: [TitleWidths.Face.Group]) -> [Character: [Double]] {
        var out: [Character: [Double]] = [:]
        for g in groups {
            let ends = Array(g.chars.unicodeScalars)
            for i in stride(from: 0, to: ends.count - 1, by: 2) { for v in ends[i].value...ends[i + 1].value { if let u = Unicode.Scalar(v) { out[Character(u)] = g.width } } }
        }
        return out
    }
    private func at(_ size: Double, _ v: [Double]) -> Double {
        let i = max(1, min(sizes.count - 1, sizes.firstIndex { $0 >= size } ?? sizes.count - 1)), t = (size - sizes[i - 1]) / (sizes[i] - sizes[i - 1])
        return v[i - 1] + (v[i] - v[i - 1]) * max(0, min(1, t))
    }
    func lineHeight(_ lang: String, bold: Bool, _ size: Double) -> Double { let f = faces["\(lang) \(bold ? "bold" : "regular")"]!; return at(size, f.line) }

    /// The widths of the characters of `pieces`, one run of text, each at its size times `scale`.
    private func measure(_ pieces: [Piece], _ lang: String, _ scale: Double) throws -> [(Character, Double)] {
        var out: [(Character, Double)] = []
        for p in pieces {
            let name = p.face(lang), face = faces[name]!, size = p.size * scale, cs = Array(p.text)
            for (i, c) in cs.enumerated() {
                guard let w = face.width[c] else { throw TitleWidths.Missing(char: c, face: name) }
                var x = at(size, w) * size / 1000
                if i + 1 < cs.count { x += (face.pairs[String([c, cs[i + 1]])] ?? 0) * size / 1000 }
                if lang == "zh-Hans", !p.bold, !p.ui, i + 1 < cs.count, "，、；：。".contains(c) { x -= (p.tight ?? p.size) * scale * 0.42 }   // as L10n.tight sets it
                out.append((c, x))
            }
        }
        return out
    }

    func width(_ piece: Piece, _ lang: String) throws -> Double { try measure([piece], lang, 1).reduce(0) { $0 + $1.1 } }

    /// How many lines `pieces` take in `width`: as many words as go in, line by line. Spaces at a line's end take no room.
    func lines(_ pieces: [Piece], _ lang: String, width: Double, scale: Double = 1, spaces: Bool = false) throws -> Int {
        let cs = try measure(pieces, lang, scale)
        var n = 1, x = 0.0, start = 0, lastBreak = 0, i = 0
        while i < cs.count {
            let (c, w) = cs[i]
            if i > start, Self.breaks(cs[i - 1].0, c, lang) { lastBreak = i }
            if c != " " || spaces && i + 1 < cs.count, x + w > width, i > start {   // `spaces`: SwiftUI sometimes wants room for the space at the end of a line too
                let to = lastBreak > start ? lastBreak : i   // a word longer than the line is broken anywhere
                n += 1; start = to; i = to; x = 0
                continue
            }
            x += w; i += 1
        }
        return n
    }

    /// May a line end between `a` and `b`?
    static func breaks(_ a: Character, _ b: Character, _ lang: String) -> Bool {
        if b == " " { return false }
        if a == " " { return true }
        let shut: Set<Character> = Set("，、。：；！？）」』】》〉”’…・ー々ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ,.!?:;)%·～〜"), open: Set<Character> = Set("（「『【《〈“‘(")
        if shut.contains(b) || open.contains(a) { return false }
        if a == "—" && b == "—" { return false }
        if a == "—" || b == "—" || a == "…" { return true }
        if a == "-" || a == "–" { return !b.isNumber }
        func wide(_ c: Character) -> Bool { c.unicodeScalars.first.map { (0x3000...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) || (0xFF00...0xFFEF).contains($0.value) } ?? false }
        return wide(a) || wide(b)
    }
}
