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
    public static func twoLines(name: String, size: Double, line: String, lineSize: Double, lang: String, width: Double) -> Bool {
        let least = Step.two.smallest(window: .infinity), small = lineSize * least
        let run = NSMutableAttributedString(string: name + " ", attributes: [.font: font(lang, bold: true, size: size * least)])
        let rest = NSMutableAttributedString(string: line, attributes: [.font: font(lang, bold: false, size: small)])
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
