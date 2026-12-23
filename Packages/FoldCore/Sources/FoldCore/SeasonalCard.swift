import Foundation

/// 圣诞小篇 《半棵树》 (docs/xmas-1.1.1.md): when the blue card is tucked into the cover. Local date only — no network, no
/// switch.
public enum SeasonalCard {
    /// December 1 to January 6, both ends included, every year, by the wall date in `calendar`'s time zone. The date is
    /// always read in the Gregorian calendar, whatever calendar the phone is set to (Buddhist, Japanese, Hebrew …).
    public static func isInSeason(_ date: Date, calendar: Calendar) -> Bool {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = calendar.timeZone
        let d = g.dateComponents([.month, .day], from: date)
        return d.month == 12 || (d.month == 1 && (d.day ?? 31) <= 6)
    }

    // 1.1.2: the card comes out of the cover by itself, once a season (docs/xmas-1.1.1.md 「1.1.2」)

    /// The year of the season's December: January 1–6 belong to the year before. nil out of season.
    public static func seasonYear(_ date: Date, calendar: Calendar) -> Int? {
        guard isInSeason(date, calendar: calendar) else { return nil }
        var g = Calendar(identifier: .gregorian)
        g.timeZone = calendar.timeZone
        let d = g.dateComponents([.year, .month], from: date)
        return d.year.map { d.month == 12 ? $0 : $0 - 1 }
    }

    /// From December 26 the greeting is no longer 「圣诞快乐」.
    public static func isAfterChristmas(_ date: Date, calendar: Calendar) -> Bool {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = calendar.timeZone
        let d = g.dateComponents([.month, .day], from: date)
        return d.month != 12 || (d.day ?? 0) > 25
    }

    /// Whether the card comes out by itself: in season (`season`: `seasonYear`), not yet this season (`offered`), to somebody who has not
    /// solved a card level, and not on the first opening of a new install, which begins with the book itself.
    public static func comesOut(season: Int?, offered: Int, played: Bool, firstOpening: Bool) -> Bool {
        guard let season else { return false }
        return offered != season && !played && !firstOpening
    }

    /// `yyyy-mm-dd` (the debug `-today` argument) as noon of that Gregorian day in the time zone; nil if it is not a day.
    public static func day(_ s: String, timeZone: TimeZone) -> Date? {
        let p = s.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard p.count == 3, let y = p[0], let m = p[1], let d = p[2] else { return nil }
        var g = Calendar(identifier: .gregorian)
        g.timeZone = timeZone
        let c = DateComponents(year: y, month: m, day: d, hour: 12)
        guard let date = g.date(from: c), g.dateComponents([.year, .month, .day], from: date) == DateComponents(year: y, month: m, day: d) else { return nil }
        return date
    }
}
