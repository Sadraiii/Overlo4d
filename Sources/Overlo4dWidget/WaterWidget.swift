#if APP_STORE
import AppIntents
#endif
import Overlo4dKit
import SwiftUI
import WidgetKit

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        dayConfiguration(
            kind: WidgetKind.water, name: "Water", description: "Glasses of water today.",
            link: "overlo4d://food", families: [.systemSmall, .accessoryCircular]
        ) { WaterView(entry: $0) }
    }
}

private struct WaterView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    private var progress: Double {
        entry.food.waterGoal > 0 ? Double(entry.food.water) / Double(entry.food.waterGoal) : 0
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: min(progress, 1)) {
                Image(systemName: "drop.fill")
            } currentValueLabel: {
                Text("\(entry.food.water)").font(Typo.display(18))
            }
            .gaugeStyle(.accessoryCircularCapacity)
        default:
            VStack(alignment: .leading, spacing: 6) {
                WidgetHeader(title: "Water", symbol: "drop.fill")
                Spacer(minLength: 0)
                BigNumber(value: "\(entry.food.water)", unit: "of \(entry.food.waterGoal) glasses", size: 46)
                Meter(progress: progress, height: 8)
                #if APP_STORE
                Button(intent: LogWaterIntent()) {
                    Label("Add a glass", systemImage: "plus")
                        .font(Typo.body(13, .bold))
                        .frame(maxWidth: .infinity)
                }
                .tint(Theme.accent)
                #endif
            }
        }
    }
}
