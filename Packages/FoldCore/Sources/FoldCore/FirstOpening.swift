import Foundation

/// Is this the first time a new install is opened? (1.1.2: the Christmas card leaves that one to the book.)
///
/// Every version since 1.0 writes `fold.doneIDs` as it launches, before anything is tapped, so whoever has opened an older version once has
/// left a trace. An older version that was installed and never opened leaves none: it counts as a new install.
public enum FirstOpening {
    /// true: a new install whose cover has not been on the screen yet; false: it has. Absent: this was not a new install.
    /// Written before anything else is saved; so a first launch that is killed (or prewarmed) before the cover shows still counts as none.
    public static let key = "fold.xmas.newInstall"
    /// The app's own keys, in every version so far.
    static let prefixes = ["fold.", "set.", "opener.", "letter.", "rule."]

    /// `stored`: the app's own defaults as saved, before this launch writes any. `hasFiles`: there is something in Documents.
    public static func isFirst(stored: [String: Any], hasFiles: Bool) -> Bool {
        if let marked = stored[key] as? Bool { return marked }
        return !hasFiles && !stored.keys.contains { k in prefixes.contains { k.hasPrefix($0) } }
    }
}
