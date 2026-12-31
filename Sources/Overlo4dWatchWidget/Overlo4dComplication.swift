import SwiftUI
import WidgetKit

/// The watch face complication: opens Overlo4d.
@main
struct Overlo4dComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Overlo4dOpen", provider: LauncherProvider()) { _ in
            ComplicationView()
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Overlo4d")
        .description("Open your training plans.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct LauncherEntry: TimelineEntry {
    let date: Date
}

/// Nothing on the face changes, so one entry is enough.
struct LauncherProvider: TimelineProvider {
    func placeholder(in context: Context) -> LauncherEntry { LauncherEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (LauncherEntry) -> Void) {
        completion(LauncherEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LauncherEntry>) -> Void) {
        completion(Timeline(entries: [LauncherEntry(date: .now)], policy: .never))
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            Label("Overlo4d", systemImage: "dumbbell.fill")
                .font(.headline)
                .widgetAccentable()
                .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Label("Overlo4d", systemImage: "dumbbell.fill")
        case .accessoryCorner:
            Image(systemName: "dumbbell.fill")
                .font(.title2)
                .widgetLabel("Overlo4d")
        default:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "dumbbell.fill").font(.title3)
            }
        }
    }
}
