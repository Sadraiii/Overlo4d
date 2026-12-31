import Overlo4dKit
import SwiftUI
import WidgetKit

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        dayConfiguration(
            kind: WidgetKind.today, name: "Today's training", description: "What's planned today, or what's up next.",
            link: "overlo4d://train", families: [.systemSmall, .systemMedium, .accessoryRectangular]
        ) { TodayView(entry: $0) }
    }
}

private struct TodayView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    private var session: DaySnapshot.Session? { entry.day.session(on: entry.date) }
    private var trained: Bool {
        entry.activity.workoutDates.contains { Calendar.current.isDate($0, inSameDayAs: entry.date) }
    }
    private var planName: String? { session?.planName ?? entry.day.upNext }

    private var headline: String {
        if trained { return "Done for today" }
        return planName ?? (session == nil ? "Rest day" : "Time to train")
    }

    private var detail: String {
        if trained { return entry.activity.lastWorkout?.name ?? "Nice work" }
        if let session { return "Planned at \(session.date.formatted(date: .omitted, time: .shortened))" }
        if let next = entry.day.sessions.first(where: { $0.date > entry.date }) {
            return "Next: \(next.date.formatted(.dateTime.weekday(.wide)))"
        }
        return entry.day.upNext == nil ? "Make a plan in Overlo4d" : entry.day.upNextDetail ?? "Up next"
    }

    /// Starts the planned workout; only offered while there is one left to do.
    private var startURL: URL? {
        guard !trained, let planName else { return nil }
        var components = URLComponents(string: "overlo4d://start")
        components?.queryItems = [URLQueryItem(name: "plan", value: planName)]
        return components?.url
    }

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Today", systemImage: "dumbbell.fill").font(Typo.body(12, .semibold)).widgetAccentable()
                Text(headline).font(Typo.body(15, .bold))
                Text(detail).font(Typo.body(12)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 4) {
                WidgetHeader(title: "Today", symbol: "dumbbell.fill")
                Spacer(minLength: 0)
                Text(headline)
                    .font(Typo.title(family == .systemSmall ? 19 : 22))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                HStack(alignment: .bottom) {
                    Text(detail)
                        .font(Typo.body(12, .medium))
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    // Small widgets take one tap target, so only the medium one gets a button.
                    if family == .systemMedium, let startURL {
                        Link(destination: startURL) {
                            Label("Start", systemImage: "play.fill")
                                .font(Typo.body(13, .bold))
                                .foregroundStyle(Theme.accentInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Theme.accent, in: .capsule)
                                .widgetAccentable()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
