import Overlo4dKit
import SwiftUI
import WidgetKit

struct SleepWidget: Widget {
    var body: some WidgetConfiguration {
        dayConfiguration(
            kind: WidgetKind.sleep, name: "Sleep", description: "Last night's score and your week. An estimate, not a medical reading.",
            link: "overlo4d://sleep", families: [.systemSmall, .systemMedium, .systemLarge, .accessoryCircular]
        ) { SleepWidgetView(entry: $0) }
    }
}

private struct SleepWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    private var night: DaySnapshot.Night? { entry.day.night(on: entry.date) }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(night?.score ?? 0), in: 0...100) {
                Image(systemName: "moon.fill")
            } currentValueLabel: {
                Text(night.map { "\($0.score)" } ?? "–").font(Typo.display(18))
            }
            .gaugeStyle(.accessoryCircular)
            .privacySensitive()
        case .systemMedium:
            HStack(spacing: 16) {
                lastNight
                week
            }
        case .systemLarge:
            VStack(alignment: .leading, spacing: 12) {
                lastNight.frame(height: 110)
                week.frame(height: 100)
                WidgetLabel(text: "Recovering")
                let tired = entry.day.tired(at: entry.date)
                if tired.isEmpty {
                    Text("All muscles rested").font(Typo.body(13, .semibold)).foregroundStyle(Theme.good)
                } else {
                    ForEach(tired.prefix(3), id: \.name) { MuscleBar(name: $0.name, progress: $0.progress) }
                }
                Spacer(minLength: 0)
            }
        default:
            lastNight
        }
    }

    private var lastNight: some View {
        VStack(alignment: .leading, spacing: 2) {
            WidgetHeader(title: "Sleep", symbol: "moon.fill")
            Spacer(minLength: 0)
            if let night {
                BigNumber(value: "\(night.score)", unit: "score", size: 46)
                    .privacySensitive()
                Text("\(sleepText(night.asleep)) of \(sleepText(entry.day.sleepGoal))")
                    .font(Typo.body(12, .medium))
                    .foregroundStyle(Theme.ink2)
                    .privacySensitive()
            } else {
                Text("No sleep logged for last night")
                    .font(Typo.body(13, .semibold))
                    .foregroundStyle(Theme.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Scores as bars, newest last.
    private var week: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetLabel(text: "Last \(entry.day.nights.count) nights")
            GeometryReader { proxy in
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(entry.day.nights, id: \.day) { night in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(night.day == self.night?.day ? Theme.accent : Theme.accentSoft)
                            .frame(height: max(4, proxy.size.height * Double(night.score) / 100))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(maxWidth: .infinity)
        .privacySensitive()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep scores")
        .accessibilityValue(entry.day.nights.map { "\($0.score)" }.joined(separator: ", "))
    }
}
