import Foundation

/// What the widget shows for one day.
struct Feast: Equatable {
    let displayDate: String
    let saint: String
    let quote: String
}

/// Swift twin of `lib/church_calendar.dart`: same JSON files, same rules.
/// `tool/ios_widget_check/run.sh` compares the two day by day.
struct ChurchCalendar {
    private struct Entry: Decodable {
        var date: String?
        var saint: String?
        var quote: String
        var priority: Int?
        var pascha_offset: Int?
        var fixed_date: String?
        var transfer_from: String?
        var transfer_offset: Int?
        var transferred_saint: String?
    }

    private static let months = [
        "january", "february", "march", "april", "may", "june",
        "july", "august", "september", "october", "november", "december",
    ]
    private static let monthsGenitive = [
        "Ιανουαρίου", "Φεβρουαρίου", "Μαρτίου", "Απριλίου", "Μαΐου", "Ιουνίου",
        "Ιουλίου", "Αυγούστου", "Σεπτεμβρίου", "Οκτωβρίου", "Νοεμβρίου", "Δεκεμβρίου",
    ]

    /// Days are counted in UTC, so that daylight saving never shifts one.
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private var fixed: [String: Entry] = [:]
    private let movable: [Entry]

    /// Reads the app's own `assets/data` folder.
    init(folder: URL) throws {
        func read(_ name: String) throws -> [Entry] {
            let data = try Data(contentsOf: folder.appendingPathComponent(name + ".json"))
            return try JSONDecoder().decode([Entry].self, from: data)
        }
        for month in Self.months {
            for entry in try read(month) {
                if let date = entry.date { fixed[String(date.dropFirst(5))] = entry }
            }
        }
        movable = try read("movable")
    }

    /// The feast of a day: a movable feast wins over the fixed one, and between
    /// two movable feasts the higher priority wins.
    func feast(year: Int, month: Int, day: Int) -> Feast? {
        let today = Self.day(year, month, day)
        var best: Entry?
        for entry in movable {
            let placed = Self.place(entry, year: year)
            guard placed.day == today else { continue }
            if best == nil || (entry.priority ?? 0) > (best?.priority ?? 0) {
                best = entry
                best?.saint = placed.saint
            }
        }
        let monthDay = String(format: "%02d-%02d", month, day)
        // 29 February has no entry of its own; St Cassian is kept with the 28th.
        let entry = best ?? fixed[monthDay] ?? (monthDay == "02-29" ? fixed["02-28"] : nil)
        guard let entry, let saint = entry.saint else { return nil }
        return Feast(displayDate: "\(day) \(Self.monthsGenitive[month - 1])", saint: saint, quote: entry.quote)
    }

    /// The feast of the calendar day that `date` falls on in `timeZone`.
    func feast(on date: Date, timeZone: TimeZone = .current) -> Feast? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return feast(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    /// Orthodox Easter Sunday in the Gregorian calendar (Meeus' Julian algorithm).
    /// The 13-day Julian offset holds for 1900-2099.
    static func pascha(_ year: Int) -> Date {
        let d = (19 * (year % 19) + 15) % 30
        let e = (2 * (year % 4) + 4 * (year % 7) - d + 34) % 7
        let n = d + e + 114
        return day(year, n / 31, n % 31 + 1 + 13)
    }

    private static func place(_ entry: Entry, year: Int) -> (day: Date, saint: String?) {
        let pascha = pascha(year)
        func offset(_ days: Int) -> Date { utc.date(byAdding: .day, value: days, to: pascha)! }
        func on(_ monthDay: String) -> Date {
            let parts = monthDay.split(separator: "-").compactMap { Int($0) }
            return day(year, parts[0], parts[1])
        }
        guard let fixedDate = entry.fixed_date, let from = entry.transfer_from else {
            return (offset(entry.pascha_offset ?? 0), entry.saint)
        }
        if pascha < on(from) { return (on(fixedDate), entry.saint) }
        return (offset(entry.transfer_offset ?? 0), entry.transferred_saint)
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
