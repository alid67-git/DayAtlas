import Foundation

/// A local calendar day, independent of time zone conversion ambiguity —
/// mirrors Android's `java.time.LocalDate` usage in DayTitle.kt/DayStore.kt.
struct LocalDay: Equatable {
    let year: Int
    let month: Int
    let day: Int

    static func today(timeZone: TimeZone = .current) -> LocalDay {
        from(date: Date(), timeZone: timeZone)
    }

    static func from(date: Date, timeZone: TimeZone = .current) -> LocalDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return LocalDay(year: comps.year ?? 1970, month: comps.month ?? 1, day: comps.day ?? 1)
    }

    var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }

    static func from(iso: String) -> LocalDay? {
        let parts = iso.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d) else {
            return nil
        }
        return LocalDay(year: y, month: m, day: d)
    }

    func shifting(days: Int, timeZone: TimeZone = .current) -> LocalDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        guard let date = calendar.date(from: comps),
              let shifted = calendar.date(byAdding: .day, value: days, to: date) else {
            return self
        }
        return LocalDay.from(date: shifted, timeZone: timeZone)
    }

    func startOfDay(timeZone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        return calendar.date(from: comps) ?? Date()
    }
}

enum DayTitle {
    private static let monthsTr = [
        "Oca", "Şub", "Mar", "Nis", "May", "Haz",
        "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara",
    ]

    static func format(_ day: LocalDay) -> String {
        "Günlük \(day.day) \(monthsTr[day.month - 1]) \(day.year)"
    }

    static func formatDistance(_ meters: Double) -> String {
        if meters < 1000 {
            return "\(Int(meters)) m"
        }
        return String(format: "%.1f km", meters / 1000.0)
    }
}

