import Foundation

/// A calendar date with no time zone attached, stored as days since 1970-01-01.
public struct Day: Hashable, Comparable, Codable, Sendable, Identifiable {
    public var n: Int
    public var id: Int { n }

    public init(_ n: Int) { self.n = n }

    public init(_ year: Int, _ month: Int, _ day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        n = era * 146097 + doe - 719468
    }

    /// The game day containing `date`. Before `resetHour` it is still "yesterday",
    /// so a late check-off counts for the day it belongs to.
    public init(_ date: Date, resetHour: Int = 0, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        var d = Day(c.year!, c.month!, c.day!)
        if c.hour! < resetHour { d.n -= 1 }
        self = d
    }

    public init(from decoder: Decoder) throws { n = try decoder.singleValueContainer().decode(Int.self) }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(n)
    }

    public var ymd: (year: Int, month: Int, day: Int) {
        let z = n + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, doy - (153 * mp + 2) / 5 + 1)
    }
    public var year: Int { ymd.year }
    public var month: Int { ymd.month }
    public var dayOfMonth: Int { ymd.day }

    /// 1 = Monday ... 7 = Sunday.
    public var weekday: Int { ((n + 3) % 7 + 7) % 7 + 1 }
    public var weekStart: Day { Day(n - weekday + 1) }
    public var monthStart: Day { let c = ymd; return Day(c.year, c.month, 1) }
    public var nextMonthStart: Day {
        let c = ymd
        return c.month == 12 ? Day(c.year + 1, 1, 1) : Day(c.year, c.month + 1, 1)
    }
    public var previousMonthStart: Day { Day(monthStart.n - 1).monthStart }

    public static func < (a: Day, b: Day) -> Bool { a.n < b.n }
    public static func + (a: Day, b: Int) -> Day { Day(a.n + b) }
    public static func - (a: Day, b: Int) -> Day { Day(a.n - b) }
    public static func - (a: Day, b: Day) -> Int { a.n - b.n }

    public func date(minute: Int = 0, calendar: Calendar = .current) -> Date {
        let c = ymd
        return calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day,
                                                  hour: minute / 60, minute: minute % 60)) ?? Date()
    }

    public static let weekdayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    public static let monthNames = ["January", "February", "March", "April", "May", "June", "July",
                                    "August", "September", "October", "November", "December"]
    public var weekdayName: String { Day.weekdayNames[weekday - 1] }
    public var weekdayShort: String { String(weekdayName.prefix(3)) }
    public var monthName: String { Day.monthNames[month - 1] }
    public var monthShort: String { String(monthName.prefix(3)) }
    /// "Jan 4"
    public var short: String { "\(monthShort) \(dayOfMonth)" }
    /// "Monday, Jan 4"
    public var long: String { "\(weekdayName), \(short)" }
}

/// Minutes after midnight shown as "0530", matching how the schedule is written.
public func clock(_ minute: Int) -> String {
    let m = ((minute % 1440) + 1440) % 1440
    let h = m / 60, r = m % 60
    return (h < 10 ? "0" : "") + "\(h)" + (r < 10 ? "0" : "") + "\(r)"
}
