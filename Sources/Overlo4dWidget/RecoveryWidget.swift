import Overlo4dKit
import SwiftUI
import WidgetKit

struct RecoveryWidget: Widget {
    var body: some WidgetConfiguration {
        dayConfiguration(
            kind: WidgetKind.recovery, name: "Recovery", description: "Muscles still recovering, estimated from your sets.",
            link: "overlo4d://recovery", families: [.systemSmall, .systemMedium]
        ) { RecoveryView(entry: $0) }
    }
}

private struct RecoveryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    var body: some View {
        let tired = entry.day.tired(at: entry.date)
        VStack(alignment: .leading, spacing: 6) {
            WidgetHeader(title: "Recovery", symbol: "bolt.heart.fill")
            if tired.isEmpty {
                Spacer(minLength: 0)
                Text("All rested")
                    .font(Typo.title(19))
                    .foregroundStyle(Theme.good)
                Text("Every muscle is ready to train.")
                    .font(Typo.body(12, .medium))
                    .foregroundStyle(Theme.ink2)
            } else if family == .systemMedium {
                Grid(horizontalSpacing: 14, verticalSpacing: 8) {
                    let shown = Array(tired.prefix(6))
                    ForEach(Array(stride(from: 0, to: shown.count, by: 2)), id: \.self) { index in
                        GridRow {
                            MuscleBar(name: shown[index].name, progress: shown[index].progress)
                            if index + 1 < shown.count {
                                MuscleBar(name: shown[index + 1].name, progress: shown[index + 1].progress)
                            } else {
                                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            } else {
                ForEach(tired.prefix(3), id: \.name) { MuscleBar(name: $0.name, progress: $0.progress) }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
