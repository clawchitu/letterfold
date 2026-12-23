import XCTest
@testable import FoldCore

/// The levels 1.1 shipped (Fixtures/ids-1.1.txt): what levels.json is checked against, never derived from it.
struct Shipped {
    let id: String, chapter: Int, dark: Bool
    static let all: [Shipped] = {
        let url = Bundle.module.url(forResource: "ids-1.1", withExtension: "txt", subdirectory: "Fixtures")!
        return try! String(contentsOf: url, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }.map { line in
            let f = line.split(separator: " ")
            return Shipped(id: String(f[1]), chapter: Int(f[0])!, dark: f.count > 2 && f[2] == "dark")
        }
    }()
    static let ids = Set(all.map(\.id))
}

extension LevelPack {
    /// 1.1's levels. The tests that name every level with a tile or a lamp look at these: a later chapter may use the tile too.
    var shipped: [Level] { levels.filter { Shipped.ids.contains($0.id) } }
    /// A chapter's levels, its 暗信 left out unless asked for.
    func chapter(_ n: Int, dark: Bool = false) -> [Level] { levels.filter { $0.chapter == n && (dark || !$0.isOptional) } }
}

/// The book's shape, whatever chapters levels.json holds.
final class BookTests: XCTestCase {
    var pack: LevelPack!
    override func setUpWithError() throws { pack = try LevelPack.bundled() }

    func testEveryShippedLevelIsStillThere() {
        XCTAssertEqual(Shipped.ids.count, Shipped.all.count)
        XCTAssertEqual(pack.shipped.map(\.id), Shipped.all.map(\.id), "an id 1.1 shipped is gone or has moved: saves are keyed by it")
        for (lv, was) in zip(pack.shipped, Shipped.all) {
            XCTAssertEqual(lv.chapter, was.chapter, lv.id)
            XCTAssertEqual(lv.isOptional, was.dark, lv.id)
        }
        XCTAssertEqual(Set(pack.levels.map(\.id)).count, pack.levels.count, "ids are unique")
    }

    /// Chapters run 1, 2, 3 … without a gap, in book order, up to the one tools/proto.lock names.
    func testChaptersRunThroughTheBook() throws {
        let chapters = try pack.levels.map { try XCTUnwrap($0.chapter, $0.id) }
        XCTAssertEqual(chapters, chapters.sorted())
        let last = try XCTUnwrap(chapters.last)
        XCTAssertEqual(Set(chapters), Set(1...last))
        XCTAssertGreaterThanOrEqual(last, Shipped.all.map(\.chapter).max()!)
        let lock = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../tools/proto.lock").standardized
        XCTAssertTrue(try String(contentsOf: lock, encoding: .utf8).split(separator: "\n").contains("max_chapter=\(last)"), "levels.json ends at chapter \(last), tools/proto.lock says otherwise")
    }

    /// check.js PAR_MAX / PAR_MAX_CH, by the chapter the level is in.
    func testParBudgetByChapter() {
        func par(_ chapter: Int?, _ tier: String) -> Int { Difficulty.parMax(for: Level(id: "t", map: ["S..G"], tier: tier, chapter: chapter)) }
        XCTAssertEqual([par(10, "hard"), par(11, "hard"), par(11, "mid"), par(11, "final")], [4, 5, 3, 6])
        XCTAssertEqual([par(13, "mid"), par(14, "mid"), par(14, "hard"), par(15, "mid"), par(16, "hard")], [3, 4, 4, 4, 5])
        XCTAssertEqual([par(17, "mid"), par(19, "hard"), par(20, "final"), par(nil, "mid"), par(nil, "final")], [4, 5, 6, 3, 5])
    }

    /// The app's own list (App/Sources/GameModel.swift): chapters 1–16 by hand, the last one shown, and that levels.json agrees with both.
    func testTheAppsChapterTableIsTheBooks() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Sources/GameModel.swift").standardized
        let src = try String(contentsOf: url, encoding: .utf8)
        func ids(_ s: Substring) -> [String] { s.matches(of: /"(\w+)"/).map { String($0.1) } }
        let table = src.matches(of: /Chapter\(id: (\d+), levelIDs: \[([^\]]*)\], unlocked: true, soon: false(?:,\s*darkIDs: \[([^\]]*)\])?\)/)
            .map { BookChapter(id: Int($0.1)!, main: ids($0.2), dark: $0.3.map(ids) ?? []) }
        XCTAssertEqual(table.map(\.id), Array(1...16))
        XCTAssertEqual(table, pack.through(chapter: 16).chapters(from: 1))
        let last = try XCTUnwrap(src.firstMatch(of: /static let lastReady = (\d+)/).flatMap { Int($0.1) })
        XCTAssertLessThanOrEqual(last, pack.levels.compactMap(\.chapter).max()!, "the app shows a chapter levels.json does not have")
    }

    /// Chapters synced before their screens are ready stay out: no level, no chapter, no slip of theirs is left in what the app gets.
    func testNothingAfterTheLastChapterIsLeft() {
        var ahead = pack!
        ahead.levels += [Level(id: "next", map: ["S.....rG"], chapter: 99), Level(id: "nextb", map: ["S..h...G"], chapter: 99), Level(id: "nowhere", map: ["S......G"])]
        for last in [16, 17, 18, 19, 20] {
            let cut = ahead.through(chapter: last)
            XCTAssertEqual(cut.levels.map(\.id), pack.levels.filter { $0.chapter! <= last }.map(\.id))
            XCTAssertEqual(cut.chapters(from: 1).map(\.id), Array(1...last))
            let order = cut.chapters(from: 1).flatMap(\.main)
            XCTAssertTrue(Set(Slips.firstLevels(cut.levels, order: order).values).isSubset(of: Set(order)))
        }
        XCTAssertEqual(ahead.through(chapter: 17).chapters(from: 17), [BookChapter(id: 17, main: ["turn17", "ride17", "shut17", "over17", "kept17"], dark: [])])
    }
}
