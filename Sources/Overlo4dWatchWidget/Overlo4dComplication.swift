import SwiftUI
import WidgetKit

/// The watch face complication: opens Overlo4d and names the plan that is up next.
@main
struct Overlo4dComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Overlo4dUpNext", provider: UpNextProvider()) { entry in
            ComplicationView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Up next")
        .description("Your next training plan.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct UpNextEntry: TimelineEntry {
    let date: Date
    let plan: String?
}

struct UpNextProvider: TimelineProvider {
    private var entry: UpNextEntry {
        UpNextEntry(date: .now, plan: UserDefaults(suiteName: "group.com.mahmud.plusultra")?.string(forKey: "watch.upNext"))
    }

    func placeholder(in context: Context) -> UpNextEntry { UpNextEntry(date: .now, plan: "Push day") }

    func getSnapshot(in context: Context, completion: @escaping (UpNextEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry)
    }

    /// The Watch app reloads this whenever the phone sends new plans.
    func getTimeline(in context: Context, completion: @escaping (Timeline<UpNextEntry>) -> Void) {
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UpNextEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label("Up next", systemImage: "dumbbell.fill").font(.caption2).widgetAccentable()
                Text(entry.plan ?? "Overlo4d").font(.headline).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Label(entry.plan ?? "Overlo4d", systemImage: "dumbbell.fill")
        case .accessoryCorner:
            Image(systemName: "dumbbell.fill")
                .font(.title2)
                .widgetLabel(entry.plan ?? "Overlo4d")
        default:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "dumbbell.fill").font(.title3)
            }
        }
    }
}
