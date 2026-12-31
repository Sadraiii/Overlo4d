import Overlo4dKit
import SwiftUI
import WidgetKit

struct MilestonesWidget: Widget {
    var body: some WidgetConfiguration {
        dayConfiguration(
            kind: WidgetKind.milestones, name: "Milestones", description: "The milestones you're closest to reaching.",
            link: "overlo4d://history", families: [.systemMedium, .systemLarge]
        ) { MilestonesView(entry: $0) }
    }
}

private struct MilestonesView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(title: "Next milestones", symbol: "trophy.fill")
            if entry.day.milestones.isEmpty {
                Text("Finish a workout to start collecting milestones.")
                    .font(Typo.body(13, .semibold))
                    .foregroundStyle(Theme.ink2)
            }
            ForEach(entry.day.milestones.prefix(family == .systemLarge ? 4 : 2), id: \.title) { goal in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label(goal.title, systemImage: goal.symbol)
                            .font(Typo.body(13, .semibold))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 4)
                        Text(goal.detail)
                            .font(Typo.body(11.5, .medium))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink3)
                    }
                    .lineLimit(1)
                    Meter(progress: goal.progress, height: 6)
                }
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
        }
    }
}
