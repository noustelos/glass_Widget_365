import SwiftUI
import WidgetKit

struct FeastEntry: TimelineEntry {
    let date: Date
    let feast: Feast
}

/// Works out each day from the JSON files bundled with the widget, so it is right
/// even when the app has not been opened for months.
struct Provider: TimelineProvider {
    private static let church: ChurchCalendar? = Bundle.main.resourceURL.flatMap {
        try? ChurchCalendar(folder: $0.appendingPathComponent("data"))
    }

    private func entry(_ date: Date) -> FeastEntry {
        FeastEntry(date: date, feast: Self.church?.feast(on: date)
            ?? Feast(displayDate: "365orthodoxy", title: "Ποιος γιορτάζει σήμερα;", quote: ""))
    }

    func placeholder(in context: Context) -> FeastEntry { entry(Date()) }

    func getSnapshot(in context: Context, completion: @escaping (FeastEntry) -> Void) {
        completion(entry(Date()))
    }

    /// Now, then each of the next seven midnights.
    func getTimeline(in context: Context, completion: @escaping (Timeline<FeastEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let midnights = (1...7).compactMap {
            calendar.date(byAdding: .day, value: $0, to: now).map(calendar.startOfDay)
        }
        completion(Timeline(entries: ([now] + midnights).map(entry), policy: .atEnd))
    }
}

struct OrthodoxyWidget: Widget {
    /// The lock screen exists only on the phone; the check on a Mac compiles the rest.
    private static var families: [WidgetFamily] {
        #if os(iOS)
        return [.systemMedium, .systemSmall, .accessoryRectangular]
        #else
        return [.systemMedium, .systemSmall]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OrthodoxyWidget", provider: Provider()) { entry in
            if #available(iOS 17.0, macOS 14.0, *) {
                FeastView(feast: entry.feast).containerBackground(FeastView.background, for: .widget)
            } else {
                FeastView(feast: entry.feast).background(FeastView.background)
            }
        }
        .configurationDisplayName("Ποιος γιορτάζει σήμερα")
        .description("Τα ονόματα και ο άγιος της ημέρας, κι ένα απόσπασμα από την Αγία Γραφή ή τους Πατέρες.")
        .supportedFamilies(Self.families)
        .contentMarginsDisabled()
    }
}
