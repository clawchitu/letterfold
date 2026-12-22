import Foundation

/// The link that goes with the card: the web version's address with the sender's name as `?by=` (its share.js reads that;
/// not `from`: WeChat adds one of its own). The app itself sends nothing anywhere: the link goes into the share sheet.
public enum CardLink {
    /// The web version's address (nil: only the picture is shared, and no name is asked for).
    public static let base: URL? = URL(string: "https://xmas.haoqianglyu.com/")
    public static let nameLimit = 20

    /// The name as it goes into the link: no control or invisible characters (line breaks, bidi overrides …; the joiners
    /// inside an emoji stay), no space at the ends, at most 20 characters. "" if nothing visible is left.
    public static func clean(_ name: String) -> String {
        var s = String.UnicodeScalarView()
        for u in name.unicodeScalars where keeps(u) { s.append(u) }
        // no real character is longer than a joined emoji's 10 scalars: this only stops piled-up combining marks
        let chars = String(s).trimmingCharacters(in: .whitespaces).filter { $0.unicodeScalars.count <= 12 }
        let out = String(chars.prefix(nameLimit)).trimmingCharacters(in: .whitespaces)
        return out.unicodeScalars.contains { !joiners.contains($0) && !$0.properties.isWhitespace } ? out : ""
    }

    /// `base?by=<name>`, the name percent-encoded down to ASCII letters, digits and `-._~`; without a name, `base`.
    public static func url(from name: String, base: URL? = CardLink.base) -> URL? {
        guard let base else { return nil }
        let n = clean(name)
        guard !n.isEmpty, let v = n.addingPercentEncoding(withAllowedCharacters: unreserved),
              var c = URLComponents(url: base, resolvingAgainstBaseURL: true) else { return base }
        // a full stop at the very end would be left out of the tappable link (share.js makeLink)
        c.percentEncodedQuery = "by=" + (v.hasSuffix(".") ? v.dropLast() + "%2E" : v)
        c.percentEncodedFragment = nil
        return c.url ?? base
    }

    /// ZWJ and the two variation selectors: they hold emoji together.
    private static let joiners: Set<Unicode.Scalar> = ["\u{200D}", "\u{FE0E}", "\u{FE0F}"]
    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    private static func keeps(_ u: Unicode.Scalar) -> Bool {
        if joiners.contains(u) { return true }
        if u.properties.isDefaultIgnorableCodePoint { return false }
        switch u.properties.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator, .surrogate, .privateUse, .unassigned: return false
        default: return true
        }
    }
}
