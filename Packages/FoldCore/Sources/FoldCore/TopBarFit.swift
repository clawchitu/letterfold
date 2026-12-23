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

    /// The level's name and line in the top bar where one line has no room: the first of these that has.
    public enum Step: Sendable, Equatable {
        /// Two lines, centred with a gap on the left that balances 「重新开始」.
        case twoBesideGap
        case two
        /// Smaller than two lines may get, and across the whole room.
        case three
        public var lines: Int { self == .three ? 3 : 2 }
        /// How far the text may shrink.
        public var smallest: Double { self == .three ? 0.65 : 0.8 }
    }
    /// `gap`: there is one to give up. `twoFit`: do two lines, shrunk as far as they may, fit beside it, or across the whole room?
    public static func step(gap: Bool, twoFit: (_ besideGap: Bool) -> Bool) -> Step {
        gap && twoFit(true) ? .twoBesideGap : twoFit(false) ? .two : .three
    }
}

#if canImport(UIKit) || canImport(AppKit)
extension TopBarFit {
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
        let small = lineSize * Step.two.smallest
        let run = NSMutableAttributedString(string: name + " ", attributes: [.font: font(lang, bold: true, size: size * Step.two.smallest)])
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
