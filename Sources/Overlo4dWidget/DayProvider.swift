import Overlo4dKit
import SwiftUI
import WidgetKit

/// Everything the newer widgets show at one moment.
struct DayEntry: TimelineEntry {
    let date: Date
    let day: DaySnapshot
    let food: FoodSnapshot
    let activity: ActivitySnapshot

    static func load(at date: Date) -> DayEntry {
        let food = FoodSnapshot.load() ?? FoodSnapshot(day: "", goalKcal: 2000)
        return DayEntry(date: date, day: .load(), food: food.on(date), activity: .load())
    }

    /// Sample data for the widget gallery only; a placed widget never shows it.
    static var preview: DayEntry {
        let now = Date.now
        let calendar = Calendar.current
        let nights = (0..<7).reversed().map { back in
            DaySnapshot.Night(day: calendar.date(byAdding: .day, value: -back, to: calendar.startOfDay(for: now)) ?? now,
                              score: [72, 81, 66, 88, 79, 84, 82][back], asleep: 7.4 * 3600)
        }
        let day = DaySnapshot(
            upNext: "Push day", upNextDetail: "6 exercises",
            muscles: [
                .init(name: "Chest", trainedAt: now.addingTimeInterval(-20 * 3600), readyAt: now.addingTimeInterval(28 * 3600)),
                .init(name: "Triceps", trainedAt: now.addingTimeInterval(-20 * 3600), readyAt: now.addingTimeInterval(10 * 3600)),
            ],
            nights: nights,
            milestones: [
                .init(title: "Workouts", symbol: "dumbbell.fill", detail: "43 of 50", progress: 0.72),
                .init(title: "Time trained", symbol: "clock.fill", detail: "41 h of 50 h", progress: 0.64),
            ]
        )
        return DayEntry(date: now, day: day, food: .placeholder, activity: .preview)
    }
}

struct DayProvider: TimelineProvider {
    /// How often recovery moves on without the app.
    private static let step: TimeInterval = 3 * 3600

    func placeholder(in context: Context) -> DayEntry { .preview }

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        completion(context.isPreview ? .preview : .load(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        let midnight = MidnightTimeline.nextMidnight
        let dates = Array(stride(from: Date.now, to: midnight, by: Self.step)) + [midnight]
        completion(Timeline(entries: dates.map(DayEntry.load), policy: .after(midnight)))
    }
}

/// The shared setup of a widget that reads `DayEntry`.
@MainActor
func dayConfiguration<Content: View>(
    kind: String, name: String, description: String, link: String, families: [WidgetFamily],
    @ViewBuilder content: @escaping @MainActor (DayEntry) -> Content
) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: DayProvider()) { entry in
        content(entry)
            .containerBackground(Theme.card, for: .widget)
            .widgetURL(URL(string: link))
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies(families)
}

/// "7 h 24".
func sleepText(_ seconds: TimeInterval) -> String {
    let minutes = Int((seconds / 60).rounded())
    return "\(minutes / 60) h \(String(format: "%02d", minutes % 60))"
}

/// A muscle and how far it has recovered.
struct MuscleBar: View {
    let name: String
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(name).font(Typo.body(12, .semibold)).foregroundStyle(Theme.ink2)
                Spacer(minLength: 4)
                Text("\(Int(progress * 100))%")
                    .font(Typo.body(11.5, .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink3)
            }
            .lineLimit(1)
            Meter(progress: progress, color: Theme.hot, height: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(Int(progress * 100)) percent recovered")
    }
}
