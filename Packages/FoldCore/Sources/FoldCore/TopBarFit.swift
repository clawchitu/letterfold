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
    /// How far the level's name and line, as one run over two lines, may shrink.
    public static let smallest = 0.8

    /// Songti in Chinese, Hiragino Mincho in Japanese, else (and while Songti is not there yet) the system's serif.
    public static func font(_ lang: String, bold: Bool, size: Double) -> CTFont {
        let name = lang.hasPrefix("ja") ? (bold ? "HiraMinProN-W6" : "HiraMinProN-W3") : lang.hasPrefix("zh") ? (bold ? "STSongti-SC-Bold" : "STSongti-SC-Regular") : nil
        #if canImport(UIKit)
        if let name, let f = UIFont(name: name, size: size) { return f as CTFont }
        let f = UIFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        return UIFont(descriptor: f.fontDescriptor.withDesign(.serif) ?? f.fontDescriptor, size: size) as CTFont
        #else
        if let name, let f = NSFont(name: name, size: size) { return f as CTFont }
        let f = NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        return (NSFont(descriptor: f.fontDescriptor.withDesign(.serif) ?? f.fontDescriptor, size: size) ?? f) as CTFont
        #endif
    }

    /// Do the name and the line go into two lines of `width`, full size or shrunk as far as they may? With a point to spare: SwiftUI
    /// measures for itself, and may come out a hair wider.
    public static func twoLines(name: String, size: Double, line: String, lineSize: Double, lang: String, width: Double) -> Bool {
        let small = lineSize * smallest
        let run = NSMutableAttributedString(string: name + " ", attributes: [.font: font(lang, bold: true, size: size * smallest)])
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
