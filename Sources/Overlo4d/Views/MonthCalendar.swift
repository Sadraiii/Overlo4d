import SwiftUI
import Overlo4dKit

/// Month grid with the days you trained, at the top of History.
struct MonthCalendar: View {
    @Environment(GymStore.self) private var gym
    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now

    private var calendar: Calendar { .current }

    var body: some View {
        let interval = calendar.dateInterval(of: .month, for: month)
        let workouts = gym.workouts.filter { interval?.contains($0.startedAt) ?? false }
        let trained = Set(workouts.map { calendar.startOfDay(for: $0.startedAt) })
        let watchDays = Set(
            gym.healthWorkouts.filter { interval?.contains($0.start) ?? false }.map { calendar.startOfDay(for: $0.start) }
                + gym.cardio.filter { interval?.contains($0.start) ?? false }.map { calendar.startOfDay(for: $0.start) }
        )
        let dayCount = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let dates = (0..<dayCount).compactMap { calendar.date(byAdding: .day, value: $0, to: month) }
        let leading = ActivitySnapshot.weekdayIndex(of: month)
        let isCurrent = calendar.isDate(month, equalTo: .now, toGranularity: .month)

        VStack(spacing: 12) {
            HStack {
                Button { shift(-1) } label: { arrow("chevron.left") }
                    .accessibilityLabel("Previous month")
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year())).display(20)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { shift(1) } label: { arrow("chevron.right") }
                    .accessibilityLabel("Next month")
                    .disabled(isCurrent)
            }
            .foregroundStyle(Theme.ink)
            .buttonStyle(.plain)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(WeekStrip.weekdaySymbols.indices, id: \.self) { index in
                    Text(WeekStrip.weekdaySymbols[index]).eyebrow(10)
                        .accessibilityHidden(true)
                }
                // Negative, so no blank shares an id with a weekday header: a lazy grid
                // leaves cells empty when ids repeat. The days are identified by date.
                ForEach(-leading..<0, id: \.self) { _ in
                    Color.clear.frame(height: 34)
                }
                ForEach(dates, id: \.self) { date in
                    let didTrain = trained.contains(calendar.startOfDay(for: date))
                    let watchOnly = !didTrain && watchDays.contains(calendar.startOfDay(for: date))
                    let isToday = calendar.isDateInToday(date)
                    Text("\(calendar.component(.day, from: date))")
                        .font(Typo.body(13, didTrain || watchOnly || isToday ? .bold : .medium))
                        .monospacedDigit()
                        .foregroundStyle(didTrain ? Theme.accentInk : (watchOnly || isToday) ? Theme.accent : Theme.ink2)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(didTrain ? Theme.accent : watchOnly ? Theme.accentSoft : .clear, in: .rect(cornerRadius: 10))
                        .overlay {
                            if isToday && !didTrain && !watchOnly {
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(Theme.line2, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            }
                        }
                        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .accessibilityValue(
                            [isToday ? "Today" : "", didTrain ? "Trained" : watchOnly ? "Other workout" : ""]
                                .filter { !$0.isEmpty }
                                .joined(separator: ", ")
                        )
                }
            }

            let other = gym.healthWorkouts.filter { interval?.contains($0.start) ?? false }.count
                + gym.cardio.filter { interval?.contains($0.start) ?? false }.count
            let days = trained.union(watchDays).count
            Text([
                "\(workouts.count) \(workouts.count == 1 ? "workout" : "workouts")",
                other > 0 ? "\(other) other" : nil,
                "\(days) \(days == 1 ? "day" : "days")",
                Fmt.volume(workouts.reduce(0) { $0 + $1.volume }),
            ].compactMap { $0 }.joined(separator: " · "))
                .font(Typo.body(12.5, .semibold))
                .foregroundStyle(Theme.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card(padding: 14, cornerRadius: 18)
        .sensoryFeedback(.selection, trigger: month)
    }

    private func arrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .frame(width: 44, height: 44)
            .contentShape(.rect)
    }

    private func shift(_ months: Int) {
        guard let next = calendar.date(byAdding: .month, value: months, to: month), next <= .now else { return }
        withAnimation(.snappy) { month = next }
    }
}
