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
