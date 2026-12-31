import Overlo4dKit
import SwiftUI
import WidgetKit

struct DashboardWidget: Widget {
    var body: some WidgetConfiguration {
        dayConfiguration(
            kind: WidgetKind.dashboard, name: "Daily dashboard", description: "Training, food, water and sleep at a glance.",
            link: "overlo4d://train", families: [.systemMedium, .systemLarge]
        ) { DashboardView(entry: $0) }
    }
}

private struct DashboardView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: DayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            WidgetHeader(title: "Today", symbol: "square.grid.2x2.fill", note: entry.date.formatted(.dateTime.weekday(.wide)))
            HStack(spacing: 8) {
                tile("Workouts", symbol: "dumbbell.fill", value: trainingValue, unit: "this week", link: "overlo4d://train")
                tile("Food", symbol: "fork.knife", value: "\(Int(abs(entry.food.remaining).rounded()))",
                     unit: entry.food.remaining < 0 ? "kcal over" : "kcal left", link: "overlo4d://food")
                tile("Water", symbol: "drop.fill", value: "\(entry.food.water)", unit: "of \(entry.food.waterGoal)",
                     link: "overlo4d://food")
                tile("Sleep", symbol: "moon.fill", value: entry.day.night(on: entry.date).map { "\($0.score)" } ?? "–",
                     unit: "score", link: "overlo4d://sleep")
            }
            if family == .systemLarge { detail }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var trainingValue: String {
        let count = entry.activity.workoutsThisWeek(entry.date)
        let goal = entry.activity.weeklyGoal ?? 0
        return goal > 0 ? "\(count)/\(goal)" : "\(count)"
    }

    private func tile(_ name: String, symbol: String, value: String, unit: String, link: String) -> some View {
        Link(destination: URL(string: link)!) {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .widgetAccentable()
                Text(value)
                    .font(Typo.display(30))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .privacySensitive()
                Text(unit)
                    .font(Typo.body(10.5, .medium))
                    .foregroundStyle(Theme.ink3)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, maxHeight: family == .systemLarge ? 78 : .infinity)
            .background(WidgetColors(mode: mode).well, in: .rect(cornerRadius: 14))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue("\(value) \(unit)")
        }
    }

    @ViewBuilder
    private var detail: some View {
        macro("Protein", entry.food.protein, entry.food.goalProtein, Theme.good)
        macro("Carbs", entry.food.carbs, entry.food.goalCarbs, Theme.accent)
        macro("Fat", entry.food.fat, entry.food.goalFat, Theme.hot)
        WidgetLabel(text: "Recovering").padding(.top, 4)
        let tired = entry.day.tired(at: entry.date)
        if tired.isEmpty {
            Text("All muscles rested").font(Typo.body(13, .semibold)).foregroundStyle(Theme.good)
        } else {
            ForEach(tired.prefix(3), id: \.name) { MuscleBar(name: $0.name, progress: $0.progress) }
        }
    }

    private func macro(_ name: String, _ eaten: Double, _ goal: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(name).font(Typo.body(11.5, .semibold)).foregroundStyle(Theme.ink2)
                Spacer()
                Text("\(Int(eaten.rounded())) / \(Int(goal)) g")
                    .font(Typo.body(11.5, .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink3)
            }
            Meter(progress: goal > 0 ? eaten / goal : 0, color: color, height: 5)
        }
    }
}
