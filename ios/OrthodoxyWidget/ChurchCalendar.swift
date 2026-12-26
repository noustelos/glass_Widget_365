import Foundation

/// What the widget shows for one day.
struct Feast: Equatable {
    let displayDate: String
    /// The large text: who celebrates or, on days without a name day and the great days of the Easter cycle, the feast.
    let title: String
    /// The small text under it: the other of the two, or empty.
    var subtitle = ""
    let quote: String
    /// The title with fewer names, for the sizes where all of them would be too small.
    var shorterTitles: [String] = []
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

    /// `names.json`: who has a name day, on a fixed or a movable day.
    private struct Names: Decodable {
        var names: [String]
        var rank: Int
        var pascha_offset: Int?
        var fixed_date: String?
        var transfer_from: String?
        var transfer_offset: Int?
        var sunday_from: String?
    }
    private struct NamesFile: Decodable { var fixed: [String: Names], movable: [Names] }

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
    private let names: NamesFile

    /// Reads the app's own `assets/data` folder.
    init(folder: URL) throws {
        func decode<T: Decodable>(_ name: String) throws -> T {
            let data = try Data(contentsOf: folder.appendingPathComponent(name + ".json"))
            return try JSONDecoder().decode(T.self, from: data)
        }
        func read(_ name: String) throws -> [Entry] { try decode(name) }
        names = try decode("names")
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

        // Who celebrates: the fixed and the movable name days of the date, the commoner first.
        let moving = names.movable.filter {
            Self.placeOf(offset: $0.pascha_offset, fixed: $0.fixed_date, from: $0.transfer_from,
                         moved: $0.transfer_offset, sunday: $0.sunday_from, year: year) == today
        }
        var shown: [String] = []
        let blocks = (names.fixed[monthDay].map { [$0] } ?? []) + moving
        for block in blocks.enumerated().sorted(by: { ($1.element.rank, $0.offset) < ($0.element.rank, $1.offset) }) {
            for name in block.element.names where !shown.contains(name) { shown.append(name) }
        }
        // Pascha, Great Week and the other great days of the Easter cycle keep the feast large.
        let feastFirst = entry.pascha_offset != nil
            && ((entry.priority ?? 0) >= 100 || moving.allSatisfy(\.names.isEmpty))
        let lines = Self.shortNames(shown), line = lines[0]
        let namesLead = !shown.isEmpty && !feastFirst
        return Feast(displayDate: "\(day) \(Self.monthsGenitive[month - 1])",
                     title: namesLead ? line : saint, subtitle: namesLead ? saint : line, quote: entry.quote,
                     shorterTitles: namesLead ? Array(lines.dropFirst()) : [])
    }

    /// Up to four names, as many as fit in 40 letters, then ever fewer down to two. No «κ.ά.»: the app shows the rest.
    private static func shortNames(_ names: [String]) -> [String] {
        func first(_ n: Int) -> String { names.prefix(n).joined(separator: ", ") }
        var n = 4
        while n > 2, first(n).count > 40 { n -= 1 }
        return n > 2 ? stride(from: min(n, max(names.count, 2)), through: 2, by: -1).map(first) : [first(2)]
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
        let date = placeOf(offset: entry.pascha_offset, fixed: entry.fixed_date, from: entry.transfer_from,
                           moved: entry.transfer_offset, sunday: nil, year: year)
        let parts = utc.dateComponents([.month, .day], from: date)
        let stays = entry.fixed_date == nil || entry.fixed_date == String(format: "%02d-%02d", parts.month!, parts.day!)
        return (date, stays ? entry.saint : entry.transferred_saint)
    }

    /// The day a movable feast or name day falls on in `year`.
    private static func placeOf(
        offset days: Int?, fixed: String?, from: String?, moved: Int?, sunday: String?, year: Int
    ) -> Date {
        let pascha = pascha(year)
        func offset(_ days: Int) -> Date { utc.date(byAdding: .day, value: days, to: pascha)! }
        func on(_ monthDay: String) -> Date {
            let parts = monthDay.split(separator: "-").compactMap { Int($0) }
            return day(year, parts[0], parts[1])
        }
        if let sunday {
            let first = on(sunday)
            return utc.date(byAdding: .day, value: (8 - utc.component(.weekday, from: first)) % 7, to: first)!
        }
        guard let fixed, let from else { return offset(days ?? 0) }
        return pascha < on(from) ? on(fixed) : offset(moved ?? 0)
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
