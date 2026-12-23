import XCTest
@testable import FoldCore

/// The Christmas card's date rule, its own save, and the link's name (docs/xmas-1.1.1.md).
final class CardTests: XCTestCase {
    private func cal(_ id: Calendar.Identifier, _ tz: String) -> Calendar {
        var c = Calendar(identifier: id); c.timeZone = TimeZone(identifier: tz)!; return c
    }
    private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    func testSeasonEdges() {
        let c = cal(.gregorian, "Asia/Shanghai")
        for (day, on) in [("2026-11-30", false), ("2026-12-01", true), ("2026-12-22", true), ("2026-12-31", true),
                          ("2027-01-01", true), ("2027-01-06", true), ("2027-01-07", false), ("2027-01-31", false),
                          ("2027-02-01", false), ("2027-06-15", false), ("2027-12-01", true), ("2028-02-29", false)] {
            XCTAssertEqual(SeasonalCard.isInSeason(SeasonalCard.day(day, timeZone: c.timeZone)!, calendar: c), on, day)
        }
        // to the second, local time
        XCTAssertFalse(SeasonalCard.isInSeason(at("2026-11-30T23:59:59+08:00"), calendar: c))
        XCTAssertTrue(SeasonalCard.isInSeason(at("2026-12-01T00:00:00+08:00"), calendar: c))
        XCTAssertTrue(SeasonalCard.isInSeason(at("2027-01-06T23:59:59+08:00"), calendar: c))
        XCTAssertFalse(SeasonalCard.isInSeason(at("2027-01-07T00:00:00+08:00"), calendar: c))
    }

    /// The same moment is in season in one place and not in another.
    func testTimeZones() {
        let start = at("2026-11-30T12:00:00Z")      // Dec 1, 02:00 in Kiritimati; Nov 30 in Los Angeles
        XCTAssertTrue(SeasonalCard.isInSeason(start, calendar: cal(.gregorian, "Pacific/Kiritimati")))
        XCTAssertFalse(SeasonalCard.isInSeason(start, calendar: cal(.gregorian, "America/Los_Angeles")))
        let end = at("2027-01-07T04:00:00Z")        // Jan 7 in Shanghai; still Jan 6 in New York
        XCTAssertFalse(SeasonalCard.isInSeason(end, calendar: cal(.gregorian, "Asia/Shanghai")))
        XCTAssertTrue(SeasonalCard.isInSeason(end, calendar: cal(.gregorian, "America/New_York")))
    }

    /// The phone's calendar setting changes nothing, on any day of two years.
    func testOtherCalendars() {
        let g = cal(.gregorian, "Asia/Tokyo")
        for id in [Calendar.Identifier.buddhist, .japanese, .chinese, .hebrew, .islamicUmmAlQura, .persian, .republicOfChina, .coptic, .indian] {
            let c = cal(id, "Asia/Tokyo")
            for n in 0..<731 {
                let d = at("2026-01-01T03:00:00Z").addingTimeInterval(Double(n) * 86400)
                let p = g.dateComponents([.month, .day], from: d)
                XCTAssertEqual(SeasonalCard.isInSeason(d, calendar: c), p.month == 12 || (p.month == 1 && p.day! <= 6), "\(id) \(d)")
            }
        }
    }

    // 1.1.2: the card comes out by itself

    func testSeasonYear() {
        let c = cal(.buddhist, "Asia/Shanghai")
        for (day, year) in [("2026-11-30", nil), ("2026-12-01", 2026), ("2026-12-31", 2026), ("2027-01-01", 2026), ("2027-01-06", 2026),
                            ("2027-01-07", nil), ("2027-12-01", 2027), ("2028-01-03", 2027)] as [(String, Int?)] {
            XCTAssertEqual(SeasonalCard.seasonYear(SeasonalCard.day(day, timeZone: c.timeZone)!, calendar: c), year, day)
        }
    }

    func testGreetingChangesAfterChristmas() {
        let c = cal(.gregorian, "Asia/Shanghai")
        for (day, late) in [("2026-12-01", false), ("2026-12-25", false), ("2026-12-26", true), ("2026-12-31", true), ("2027-01-01", true), ("2027-01-06", true)] {
            XCTAssertEqual(SeasonalCard.isAfterChristmas(SeasonalCard.day(day, timeZone: c.timeZone)!, calendar: c), late, day)
        }
        XCTAssertFalse(SeasonalCard.isAfterChristmas(at("2026-12-25T23:59:59+08:00"), calendar: c))
        XCTAssertTrue(SeasonalCard.isAfterChristmas(at("2026-12-26T00:00:00+08:00"), calendar: c))
    }

    func testWhenTheCardComesOut() {
        let comes = { SeasonalCard.comesOut(season: $0, offered: $1, played: $2, firstOpening: $3) } as (Int?, Int, Bool, Bool) -> Bool
        XCTAssertTrue(comes(2026, 0, false, false))
        XCTAssertTrue(comes(2027, 2026, false, false), "again the next season")
        XCTAssertFalse(comes(2026, 2026, false, false), "once a season")
        XCTAssertFalse(comes(nil, 0, false, false), "out of season")
        XCTAssertFalse(comes(2026, 0, true, false), "played")
        XCTAssertFalse(comes(2026, 0, false, true), "a new install's first opening is the book's")
    }

    /// Anything that is not clearly a new install is an update.
    func testFirstOpening() {
        let now = at("2026-12-23T08:00:00Z"), old = at("2026-11-02T08:00:00Z")
        let first = { FirstOpening.isFirst(stored: $0, hasFiles: $1, container: $2, bundle: $3) } as ([String: Any], Bool, Date?, Date?) -> Bool
        XCTAssertTrue(first([:], false, now, now))
        XCTAssertTrue(first(["AppleLanguages": ["ja"]], false, now, now.addingTimeInterval(90)), "the system's own keys say nothing")
        // what 1.0, 1.1 and 1.1.1 leave behind when they are opened and closed again
        XCTAssertFalse(first(["fold.doneIDs": [String](), "fold.slipsSeen": [String](), "fold.slipsIntroduced": true], false, now, now))
        XCTAssertFalse(first(["set.lang": "ja"], false, now, now))
        XCTAssertFalse(first([:], true, now, now))
        XCTAssertFalse(first([:], false, old, now), "an older version, never opened")
        XCTAssertFalse(first([:], false, nil, now)); XCTAssertFalse(first([:], false, now, nil))
        // its own mark goes before everything
        XCTAssertTrue(first([FirstOpening.key: true, "fold.doneIDs": [String]()], false, now, now), "killed before the cover was seen")
        XCTAssertFalse(first([FirstOpening.key: false, "fold.doneIDs": [String]()], false, now, now), "the second opening")
    }

    @MainActor func testOfferedIsKept() {
        let suite = "letterfold.card.tests.\(UUID().uuidString)", d = UserDefaults(suiteName: suite)!
        defer { d.removePersistentDomain(forName: suite) }
        let p = CardProgress(d)
        XCTAssertEqual(p.offered, 0)
        p.markOffered(nil); XCTAssertNil(d.object(forKey: CardProgress.offeredKey))
        p.markOffered(2026)
        XCTAssertEqual(CardProgress(d).offered, 2026); XCTAssertFalse(p.played)
        p.reset(); XCTAssertEqual(CardProgress(d).offered, 0)
    }

    func testDebugDay() {
        let tz = TimeZone(identifier: "Asia/Shanghai")!
        XCTAssertEqual(SeasonalCard.day("2027-01-07", timeZone: tz), at("2027-01-07T12:00:00+08:00"))
        for bad in ["", "2027", "2027-13-01", "2027-02-30", "2027-1", "x-y-z", "2027-01-07-1"] { XCTAssertNil(SeasonalCard.day(bad, timeZone: tz), bad) }
    }

    @MainActor func testProgressIsItsOwn() {
        let suite = "letterfold.card.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        defer { d.removePersistentDomain(forName: suite) }
        d.set(["bridge"], forKey: SavedProgress.idsKey)
        let ids = ["a", "b", "c", "tree"]
        let p = CardProgress(d)
        XCTAssertFalse(p.played); XCTAssertFalse(p.finished); XCTAssertEqual(p.ribbon, [])
        p.win("a", levels: ids, path: [Cell(1, 1)])
        XCTAssertTrue(p.played); XCTAssertFalse(p.finished); XCTAssertEqual(p.ribbon, [], "only the last level leaves a ribbon")
        for id in ids.dropFirst() { p.win(id, levels: ids, path: [Cell(2, 5), Cell(3, 5)]) }
        let again = CardProgress(d)
        XCTAssertTrue(again.finished); XCTAssertEqual(again.solved, Set(ids)); XCTAssertEqual(again.ribbon, [Cell(2, 5), Cell(3, 5)])
        again.win("tree", levels: ids, path: [Cell(4, 4)])
        XCTAssertEqual(CardProgress(d).ribbon, [Cell(4, 4)], "a replay leaves its own ribbon")
        // the book's save is as it was, and its reset leaves the card alone
        XCTAssertEqual(SavedProgress.load(d), ["bridge"])
        SavedProgress.resetAll(d)
        XCTAssertTrue(CardProgress(d).finished)
        again.reset()
        XCTAssertFalse(CardProgress(d).played)
        let keys = d.persistentDomain(forName: suite)?.keys.filter { $0.hasPrefix("fold.xmas") } ?? []
        XCTAssertEqual(Array(keys), [])
    }

    private let web = URL(string: "https://example.com/card/?v=1")!
    /// What the web page reads back: the `by` of the query, decoded.
    private func readBack(_ u: URL?) -> String? {
        guard let s = u?.absoluteString, let r = s.range(of: "?by=") else { return nil }
        let v = s[r.upperBound...]
        XCTAssertTrue(v.utf8.allSatisfy { $0 < 128 }, s)
        XCTAssertNil(v.rangeOfCharacter(from: CharacterSet(charactersIn: "#&=?/<>\"' +")), s)
        return String(v).removingPercentEncoding
    }

    func testLinkCarriesTheName() {
        XCTAssertEqual(CardLink.url(from: "小布")?.absoluteString, "https://xmas.haoqianglyu.com/?by=%E5%B0%8F%E5%B8%83")
        XCTAssertEqual(CardLink.url(from: "J.")?.absoluteString, "https://xmas.haoqianglyu.com/?by=J%2E", "a last full stop would fall out of the tappable link")
        XCTAssertEqual(CardLink.url(from: " ")?.absoluteString, "https://xmas.haoqianglyu.com/")
        XCTAssertNil(CardLink.url(from: "小布", base: nil))
        XCTAssertEqual(CardLink.url(from: "小布", base: web)?.absoluteString, "https://example.com/card/?by=%E5%B0%8F%E5%B8%83")
        for n in ["小布", "さくら", "ガギグ", "지민", "👩🏻‍❤️‍💋‍👨🏼", "👨‍👩‍👧‍👦 家", "🇨🇳", "❤️", "José", "Ann Lee", "O'Brien & Co"] {
            XCTAssertEqual(readBack(CardLink.url(from: n, base: web)), n)
        }
        XCTAssertEqual(readBack(CardLink.url(from: "  小布 \n", base: web)), "小布")
    }

    func testHostileNames() {
        for n in ["", "   ", "\n\t", "\u{200D}", "\u{FE0F}\u{200D}", "\u{202E}", "\u{3164}", "\u{0}"] {
            XCTAssertEqual(CardLink.url(from: n, base: web), web, "nothing visible: the bare link")
        }
        XCTAssertEqual(CardLink.clean("a\u{0}b\u{7}c\r\nd\u{85}e\u{2028}f"), "abcdef")
        XCTAssertEqual(CardLink.clean("\u{202E}evil\u{202C}\u{200B}\u{FEFF}"), "evil")
        for n in ["</script><b>", "\"><img src=x>", "#from=x&to=y", "%00%0a", "../../?q", "javascript:1", "a+b"] {
            XCTAssertEqual(readBack(CardLink.url(from: n, base: web)), n)
        }
        XCTAssertEqual(CardLink.clean(String(repeating: "字", count: 500)).count, 20)
        XCTAssertEqual(CardLink.clean(String(repeating: "👨‍👩‍👧‍👦", count: 30)), String(repeating: "👨‍👩‍👧‍👦", count: 20))
        XCTAssertEqual(CardLink.clean(String(repeating: "x", count: 19) + " yz"), String(repeating: "x", count: 19), "no space left at the cut")
        let zalgo = "z" + String(repeating: "\u{0301}", count: 5000) + "ok"
        XCTAssertEqual(CardLink.clean(zalgo), "ok")
        XCTAssertLessThan(CardLink.url(from: String(repeating: "👩🏻‍❤️‍💋‍👨🏼", count: 99), base: web)!.absoluteString.utf8.count, 3000)
        // a base that has a fragment already: ours replaces it
        XCTAssertEqual(CardLink.url(from: "a", base: URL(string: "https://e.com/#x")!)?.absoluteString, "https://e.com/?by=a")
    }
}
