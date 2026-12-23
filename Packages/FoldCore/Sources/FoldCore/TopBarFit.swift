#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What has room at the top of a level's screen, worked out from widths alone.
public enum TopBarFit {
    /// The 「走」 ribbon hangs on the window's edge: a wide window (never a phone), and no square ever comes under it (`reach`: how far
    /// right the squares get, `ribbon`: its width to touch).
    public static func ribbonHangs(window: Double, reach: Double, ribbon: Double) -> Bool { window >= 600 && reach <= window - ribbon }

    // What the screen is laid out with and TitleFitTests reckons with, in points.
    /// The bar: its height, its margin, a button's side, what is between two; the title's margin inside its room, and the empty button on
    /// its left that balances 「重新开始」.
    public static let height = 48.0, margin = 8.0, button = 44.0, spacing = 4.0, inside = 8.0, gap = 48.0
    /// The title's own room, `right` buttons after it and 「书」 before it.
    public static func room(window: Double, right: Int) -> Double { window - sides(right: right) - 2 * inside }
    /// What the bar's margins and buttons take of the window.
    public static func sides(right: Int) -> Double { 2 * margin + Double(right + 1) * (button + spacing) }
    /// The name and the sentence at the default text size: on one line (`.headline`, `.subheadline`), on two or three (`.subheadline`), under
    /// the bar (`.title`, `.title2`).
    public static let oneLine = (name: 17.0, line: 15.0), manyLines = (name: 15.0, line: 14.0), large = (name: 28.0, line: 24.0)
    /// Under the bar: from either edge, between the two, and below them.
    public static let largeEdge = 20.0, largeSpacing = 4.0, largeBelow = 8.0

    /// A title's face by its PostScript name, nil for the system's serif, and its weight (as UIFont.Weight has it: 0 regular, 0.3 semibold).
    public static func face(_ lang: String, bold: Bool) -> (name: String?, weight: Double) {
        (lang.hasPrefix("ja") ? (bold ? "HiraMinProN-W6" : "HiraMinProN-W3") : lang.hasPrefix("zh") ? (bold ? "STSongti-SC-Bold" : "STSongti-SC-Regular") : nil, bold ? 0.3 : 0)
    }

    /// The level's name and line in the top bar where one line has no room: the first of these that has.
    public enum Step: Sendable, Equatable {
        /// Two lines, centred with a gap on the left that balances 「重新开始」.
        case twoBesideGap
        case two
        /// Smaller than two lines may get, and across the whole room.
        case three
        public var lines: Int { self == .three ? 3 : 2 }
        /// How far the text may shrink. In a window narrower than any phone's own (Display Zoom's 320 pt) three lines shrink as far as
        /// they must.
        public func smallest(window: Double) -> Double { self != .three ? 0.8 : window < 375 ? 0.4 : 0.65 }
    }
    /// `gap`: there is one to give up. `twoFit`: do two lines, shrunk as far as they may, fit beside it, or across the whole room?
    public static func step(gap: Bool, twoFit: (_ besideGap: Bool) -> Bool) -> Step {
        gap && twoFit(true) ? .twoBesideGap : twoFit(false) ? .two : .three
    }
}

/// The words under the footer's glyphs: all of them, whole, or none.
public enum FooterFit {
    // What the screen is laid out with and FooterFitTests reckons with: the row's height, a button's; outside the plate, inside it, between
    // two buttons; the words' size by default, the least it starts from; the height one line of two may take.
    public static let height = 64.0, button = 52.0, edge = 12.0, inside = 6.0, spacing = 4.0, size = 13.0, leastSize = 12.0, tallest = 15.75
    /// UIFont.Weight's, regular or, under the system's Bold Text, semibold: the words are measured in the weight they are drawn in.
    public static func weight(boldText: Bool) -> Double { boldText ? 0.3 : 0 }
    /// The room one of `count` buttons has for its word, with a point to spare.
    public static func room(_ width: Double, count: Int) -> Double { (width - 2 * (edge + inside) - spacing * Double(count - 1)) / Double(count) - 1 }

    /// One type size for the whole row, at most a fifth under `size`, and each word's lines: one if nine tenths of the size do for that,
    /// else up to two. A word is never broken, but Chinese and Japanese, which have no spaces, break in the middle. Two lines may be no
    /// taller than leaves the footer its height. nil: some word has no room, the row does without words.
    public static func set(_ words: [String], lang: String, room: Double, size: Double, width: (String, Double) throws -> Double) rethrows -> (size: Double, lines: [[String]])? {
        for (least, two) in [(0.9, false), (0.8, true)] {
            for k in stride(from: 1.0, through: least - 1e-9, by: -0.02) {
                var out: [[String]] = []
                for word in words {
                    if try width(word, size * k) <= room { out.append([word]); continue }
                    guard two, size * k * 1.22 <= tallest else { break }
                    let cs = Array(word), cuts: [([Character], [Character])] = lang.hasPrefix("zh") || lang.hasPrefix("ja")
                        ? [(Array(cs[..<(cs.count / 2)]), Array(cs[(cs.count / 2)...]))]
                        : cs.indices.filter { cs[$0] == " " }.map { (Array(cs[..<$0]), Array(cs[($0 + 1)...])) }
                    guard let cut = try cuts.first(where: { try width(String($0.0), size * k) <= room && width(String($0.1), size * k) <= room }) else { break }
                    out.append([String(cut.0), String(cut.1)])
                }
                if out.count == words.count { return (size * k, out) }
            }
        }
        return nil
    }
}

/// Where the rule line goes: whole, never out of the safe area, and off the squares if there is any way.
public enum ToastFit {
    public enum Place: String, Sendable {
        /// In the larger empty band beside the squares, above or below them.
        case above, below
        /// Over the large title; between the bar's buttons; over the bar from edge to edge.
        case title, bar, across
        /// No size has room anywhere: from the top of the safe area down, over the outermost squares.
        case squares
    }
    public struct Spot: Equatable, Sendable {
        public var place: Place, size: Double, compact: Bool, lines: Int
        /// The bubble's top and height from the top of the board's area, and what is left free on either side of it.
        public var top: Double, height: Double, left: Double, right: Double
    }
    /// The bubble's padding, across and down.
    public static func padding(compact: Bool) -> (h: Double, v: Double) { compact ? (12, 6) : (16, 10) }
    /// A line of the system's face, no less than SwiftUI makes it.
    public static func line(_ size: Double) -> Double { (1.2 * size + 0.3).rounded(.up) }
    /// `.footnote` by text size, from the largest down; the last is the default.
    public static let steps: [Double] = [44, 38, 33, 27, 23, 19, 17, 15, 13]

    /// `above`, `below`: the bands beside the squares, `height` that of the board's whole area, `title` the large title's over it. `bar`: what the
    /// buttons take on either side. `ribbon`: 「走」 on the trailing edge, top to bottom. `callout`, `footnote`: the two sizes it comes in.
    /// `lines`: how many the text takes in a size and width, nil if a word would be broken.
    /// In turn, for one size after the other: beside the squares; over the title; between the bar's buttons; over the whole bar (it lets
    /// taps through); then all that a tenth and a fifth smaller, then at the smaller text sizes.
    public static func spot(above: Double, below: Double, height: Double, title: Double, width: Double, bar: (Double, Double), ribbon: ClosedRange<Double>?,
                            callout: Double, footnote: Double, lines: (_ size: Double, _ width: Double) throws -> Int?) rethrows -> Spot {
        let safe = -(title + TopBarFit.height)
        func bubble(_ size: Double, _ compact: Bool, _ left: Double, _ right: Double) throws -> (n: Int, h: Double)? {
            let p = padding(compact: compact)
            return try lines(size, width - left - right - 2 * p.h).map { ($0, Double($0) * line(size) + 2 * p.v) }
        }
        let passes = [[(callout, false), (footnote, true)], [(footnote * 0.9, true)], [(footnote * 0.8, true)]] + steps.filter { $0 < footnote * 0.8 }.map { [($0, true)] }
        for pass in passes {
            for (size, compact) in pass {
                for edge in [24.0, 50] {   // the second beside the ribbon
                    guard let b = try bubble(size, compact, edge, edge), b.h + 8 <= max(above, below) else { break }
                    let up = above > below, top = (up ? above / 2 : height - below / 2) - b.h / 2
                    if edge == 24, let ribbon, top + b.h > ribbon.lowerBound, top < ribbon.upperBound { continue }
                    return Spot(place: up ? .above : .below, size: size, compact: compact, lines: b.n, top: top, height: b.h, left: edge, right: edge)
                }
            }
            for (place, left, right, ceiling) in [(Place.title, 24.0, 24.0, -title), (.bar, bar.0, bar.1, safe), (.across, 8, 8, safe)] where place != .title || title > 0 {
                for (size, compact) in pass {
                    if let b = try bubble(size, compact, left, right), above - 4 - b.h >= ceiling {
                        return Spot(place: place, size: size, compact: compact, lines: b.n, top: above - 4 - b.h, height: b.h, left: left, right: right)
                    }
                }
            }
        }
        let size = min(footnote * 0.8, steps.last!), p = padding(compact: true), n = try lines(size, width - 16 - 2 * p.h) ?? 1, h = Double(n) * line(size) + 2 * p.v
        return Spot(place: .squares, size: size, compact: true, lines: n, top: safe, height: h, left: 8, right: 8)
    }
}

/// Where 「走」's panel stands in a wide window, and how far the book steps aside for it. All in the window's points.
public struct WalkPanelPlace: Equatable, Sendable {
    public static let width = 200.0, margin = 8.0
    /// On the side where the open book leaves more room; the right, 「走」's own side, when both are the same.
    public let onLeft: Bool
    /// The book moves by this (< 0: to the left) while the panel is open.
    public let aside: Double

    /// `flat`: from the first to the last square of the open book. `sweep`: from the farthest left to the farthest right a square gets
    /// while the page turns. The book moves just as far as keeps every square `margin` off the panel, and never so far that one
    /// comes nearer than `margin` to the other edge: what still overlaps then, overlaps.
    public init(window: Double, flat: ClosedRange<Double>, sweep: ClosedRange<Double>) {
        let left = sweep.lowerBound, right = window - sweep.upperBound, needed = Self.width + 2 * Self.margin
        onLeft = flat.lowerBound > window - flat.upperBound + 1
        let move = max(0, onLeft ? min(needed - left, right - Self.margin) : min(needed - right, left - Self.margin))
        aside = onLeft ? move : -move
    }
}

#if canImport(UIKit) || canImport(AppKit)
extension ToastFit {
    public static func font(_ size: Double, boldText: Bool) -> CTFont {
        #if canImport(UIKit)
        UIFont.systemFont(ofSize: size, weight: .init(FooterFit.weight(boldText: boldText))) as CTFont
        #else
        NSFont.systemFont(ofSize: size, weight: .init(FooterFit.weight(boldText: boldText))) as CTFont
        #endif
    }
    /// The lines `text` takes in `width`, a point to spare, broken as they are to be drawn; nil if a word would be broken.
    public static func broken(_ text: String, lang: String, size: Double, width: Double, boldText: Bool) -> [String]? {
        let f = font(size, boldText: boldText), text = text as NSString, korean = lang.hasPrefix("ko")
        let setter = CTTypesetterCreateWithAttributedString(NSAttributedString(string: text as String, attributes: [.font: f]))
        let gap = CharacterSet.whitespacesAndNewlines
        var at = 0, out: [String] = []
        while at < text.length {
            var end = at + max(1, CTTypesetterSuggestLineBreak(setter, at, width - 1))
            if end < text.length, let a = Unicode.Scalar(text.character(at: end - 1)), let b = Unicode.Scalar(text.character(at: end)), !gap.contains(a), !gap.contains(b) {
                let letters = CharacterSet.alphanumerics, wide = { (c: Unicode.Scalar) in (0x2E80...0xABFF).contains(c.value) || c.value >= 0xF900 && c.value < 0xFFF0 }
                if korean {   // between words, or beside a dash, as SwiftUI does
                    func may(_ i: Int) -> Bool { if i == 0 { return true }; let (a, b) = (text.character(at: i - 1), text.character(at: i)); return [0x20, 0x0A, 0x2014, 0x2026].contains(a) || b == 0x2014 && a != 0x2014 }
                    while end > at, !may(end) { end -= 1 }
                    if end == at { return nil }
                } else if letters.contains(a), letters.contains(b), !wide(a), !wide(b) { return nil }
            }
            out.append(text.substring(with: NSRange(location: at, length: end - at)).trimmingCharacters(in: gap))
            at = end
        }
        return out
    }
}
extension TopBarFit {
    /// Songti in Chinese, Hiragino Mincho in Japanese, else (and while Songti is not there yet) the system's serif.
    public static func font(_ lang: String, bold: Bool, size: Double) -> CTFont {
        let (name, weight) = face(lang, bold: bold)
        #if canImport(UIKit)
        if let name, let f = UIFont(name: name, size: size) { return f as CTFont }
        let f = UIFont.systemFont(ofSize: size, weight: .init(weight))
        return UIFont(descriptor: f.fontDescriptor.withDesign(.serif) ?? f.fontDescriptor, size: size) as CTFont
        #else
        if let name, let f = NSFont(name: name, size: size) { return f as CTFont }
        let f = NSFont.systemFont(ofSize: size, weight: .init(weight))
        return (NSFont(descriptor: f.fontDescriptor.withDesign(.serif) ?? f.fontDescriptor, size: size) ?? f) as CTFont
        #endif
    }

    /// Do the name and the line go into two lines of `width`, full size or shrunk as far as they may? With a point to spare: SwiftUI
    /// measures for itself, and may come out a hair wider.
    public static func twoLines(name: String, size: Double, line: String, lineSize: Double, lang: String, width: Double, boldText: Bool = false) -> Bool {
        let least = Step.two.smallest(window: .infinity), small = lineSize * least
        let run = NSMutableAttributedString(string: name + " ", attributes: [.font: font(lang, bold: true, size: size * least)])
        let rest = NSMutableAttributedString(string: line, attributes: [.font: font(lang, bold: boldText, size: small)])
        if lang.hasPrefix("zh") {   // as L10n.tight sets it
            for (i, c) in line.utf16.enumerated() where i < line.utf16.count - 1 && "，、；：。".utf16.contains(c) {
                rest.addAttribute(.kern, value: -small * 0.42, range: NSRange(location: i, length: 1))
            }
        }
        run.append(rest)
        let text = run.string as NSString, setter = CTTypesetterCreateWithAttributedString(run)
        var at = 0
        for _ in 0..<2 where at < text.length {
            var end = at + CTTypesetterSuggestLineBreak(setter, at, width - 1)
            // Korean breaks between words, as SwiftUI does; CoreText would break inside one
            if lang.hasPrefix("ko"), end < text.length, text.character(at: end - 1) != 32 {
                let space = text.range(of: " ", options: .backwards, range: NSRange(location: at, length: end - at))
                if space.location != NSNotFound { end = space.location + 1 }
            }
            at = end
        }
        return at >= text.length
    }
}
#endif
