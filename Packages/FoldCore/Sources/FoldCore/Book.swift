import Foundation

/// A chapter as levels.json has it: its letters in order, its 「暗信」 apart.
public struct BookChapter: Equatable, Sendable {
    public let id: Int
    public let main: [String]
    public let dark: [String]
}

extension LevelPack {
    /// The pack as far as chapter `last`. levels.json is synced ahead of the app's screens, so the app cuts it here, once, and everything
    /// that lists, counts, unlocks or starts levels works on what is left. A level that does not name its chapter stays out too.
    public func through(chapter last: Int) -> LevelPack {
        var p = self
        p.levels.removeAll { ($0.chapter ?? .max) > last }
        return p
    }

    /// The chapters from `first` on, in book order.
    public func chapters(from first: Int) -> [BookChapter] {
        let ids = Set(levels.compactMap(\.chapter)).filter { $0 >= first }
        return ids.sorted().map { n in
            let own = levels.filter { $0.chapter == n }
            return BookChapter(id: n, main: own.filter { !$0.isOptional }.map(\.id), dark: own.filter(\.isOptional).map(\.id))
        }
    }
}
