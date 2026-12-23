import Foundation

/// Is this the first time a new install is opened? (1.1.2: the Christmas card leaves that one to the book.) Everything that is not
/// clearly a new install counts as an update.
///
/// Every version writes `fold.doneIDs` as it launches, before anything is tapped, so a save of any kind means the app was here before.
/// An older version that was installed and never opened leaves no save, but its data container is older than the bundle.
public enum FirstOpening {
    /// true: a new install whose cover has not been on the screen yet; false: it has. Absent: this was not a new install.
    /// Written before anything else is saved; so a first launch that is killed (or prewarmed) before the cover shows still counts as none.
    public static let key = "fold.xmas.newInstall"
    /// The app's own keys, in every version so far.
    static let prefixes = ["fold.", "set.", "opener.", "letter.", "rule."]
    /// The container and the bundle of one install are made within this long of each other (a slow download lies between them).
    static let slack: TimeInterval = 3600

    /// `stored`: the app's own defaults as saved, before this launch writes any. `container` / `bundle`: when the data container and the
    /// installed bundle's folder were made.
    public static func isFirst(stored: [String: Any], hasFiles: Bool, container: Date?, bundle: Date?) -> Bool {
        if let marked = stored[key] as? Bool { return marked }
        if hasFiles || stored.keys.contains(where: { k in prefixes.contains { k.hasPrefix($0) } }) { return false }
        guard let container, let bundle else { return false }
        return abs(bundle.timeIntervalSince(container)) < slack
    }
}
