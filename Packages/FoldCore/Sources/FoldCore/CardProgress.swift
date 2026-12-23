import Foundation
import Observation

/// The Christmas card's own save, under `fold.xmas.*`. It never reads or writes the book's keys (`SavedProgress`), and
/// the book's reset does not touch it.
@MainActor @Observable
public final class CardProgress {
    public static let shared = CardProgress()

    public static let solvedKey = "fold.xmas.solved"
    public static let finishedKey = "fold.xmas.finished"
    public static let ribbonKey = "fold.xmas.ribbon"
    public static let offeredKey = "fold.xmas.offered"

    /// The card levels solved, by id.
    public private(set) var solved: Set<String>
    /// All of the card has been solved once: it opens on the ending.
    public private(set) var finished: Bool
    /// The way walked in the last win of the last level: this player's ribbon on the tree.
    public private(set) var ribbon: [Cell]
    /// At least one card level solved: the card stays in the book, on the map, all year.
    public var played: Bool { !solved.isEmpty }

    /// The season (`SeasonalCard.seasonYear`) in which the card last came out by itself, or was opened; 0: never.
    public private(set) var offered: Int

    @ObservationIgnored private let d: UserDefaults

    public init(_ d: UserDefaults = .standard) {
        self.d = d
        solved = Set(d.stringArray(forKey: Self.solvedKey) ?? [])
        finished = d.bool(forKey: Self.finishedKey)
        ribbon = Self.cells(d.string(forKey: Self.ribbonKey) ?? "")
        offered = d.integer(forKey: Self.offeredKey)
    }

    /// The card has been seen this season: it will not come out by itself again. nil (out of season): nothing to note.
    public func markOffered(_ season: Int?) {
        guard let season, season != offered else { return }
        offered = season
        d.set(season, forKey: Self.offeredKey)
    }

    /// A card level is won. `levels`: the card's level ids in order; the last one's `path` becomes the ribbon.
    public func win(_ id: String, levels: [String], path: [Cell]) {
        solved.insert(id)
        d.set(solved.sorted(), forKey: Self.solvedKey)
        if id == levels.last, !path.isEmpty {
            ribbon = path
            d.set(path.map(\.description).joined(separator: " "), forKey: Self.ribbonKey)
        }
        if !finished, !levels.isEmpty, solved.isSuperset(of: levels) {
            finished = true
            d.set(true, forKey: Self.finishedKey)
        }
    }

    public func reset() {
        solved = []; finished = false; ribbon = []; offered = 0
        for k in [Self.solvedKey, Self.finishedKey, Self.ribbonKey, Self.offeredKey] { d.removeObject(forKey: k) }
    }

    /// "2,5 3,5 …" (`Cell.description`); anything unreadable is dropped.
    private static func cells(_ s: String) -> [Cell] {
        s.split(separator: " ").compactMap { w in
            let p = w.split(separator: ",").compactMap { Int($0) }
            return p.count == 2 ? Cell(p[0], p[1]) : nil
        }
    }
}
