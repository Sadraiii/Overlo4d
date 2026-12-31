import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// One muscle's sets and training days week by week.
struct MuscleTrendCard: View {
    @Environment(GymStore.self) private var gym
    @State private var chosen: Muscle?

    private static let weekCount = 12
    private static let recentWeeks = 4

    private struct Week {
        let start: Date
        let sets: [Muscle: Double]
        let days: [Muscle: Int]
    }

    /// Oldest first, ending with the current week.
    private var weeks: [Week] {
        let calendar = Calendar.current
        let current = gym.weekStart(.now)
        return (0..<Self.weekCount).reversed().compactMap { back in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -back, to: current),
                  let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start)
            else { return nil }
            let interval = DateInterval(start: start, end: end)
            return Week(start: start, sets: gym.weeklyMuscleSets(in: interval), days: gym.muscleTrainingDays(in: interval))
        }
    }

    var body: some View {
        let weeks = weeks
        // Most-trained first, so the picker opens on something with a history.
        let totals = weeks.reduce(into: [Muscle: Double]()) { $0.merge($1.sets, uniquingKeysWith: +) }
        let muscles = totals.filter { $0.value > 0 }.sorted { $0.value > $1.value }.map(\.key)
        if let muscle = chosen ?? muscles.first {
            let recent = weeks.suffix(Self.recentWeeks)
            let perWeek = Double(recent.reduce(0) { $0 + ($1.days[muscle] ?? 0) }) / Double(Self.recentWeeks)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Muscle over time").display(16)
                    Spacer()
                    Picker("Muscle", selection: Binding(get: { muscle }, set: { chosen = $0 })) {
                        ForEach(muscles, id: \.self) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                }
                Text("Trained \(perWeek.formatted(.number.precision(.fractionLength(0...1)))) times a week over the last \(Self.recentWeeks) weeks")
                    .font(Typo.body(13))
                    .foregroundStyle(Theme.ink2)
                TrendChart(
                    points: weeks.map { .init(date: $0.start, value: $0.sets[muscle] ?? 0) },
                    goal: nil,
                    format: { "\($0.formatted(.number.precision(.fractionLength(0...1)))) sets that week" }
                )
            }
            .card(padding: 14)
        }
    }
}
