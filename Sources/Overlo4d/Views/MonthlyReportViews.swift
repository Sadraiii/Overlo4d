import SwiftUI
import Overlo4dCore
import Overlo4dKit

struct MonthRoute: Hashable {
    let month: Date
}

/// Months with a workout, newest first.
struct MonthList: View {
    @Environment(GymStore.self) private var gym

    var body: some View {
        let months = MonthlyReport.months(with: gym.sessionSummaries)
        List(months, id: \.self) { month in
            NavigationLink(value: MonthRoute(month: month)) {
                Text(month.formatted(.dateTime.month(.wide).year())).display(20)
            }
            .cardRow()
        }
        .screenBackground()
        .overlay {
            if months.isEmpty {
                EmptyStateView(symbol: "calendar", title: "No months yet", message: "Finish a workout and its month shows up here.")
            }
        }
    }
}

/// One month of training and food against the month before.
struct MonthlyReportView: View {
    @Environment(GymStore.self) private var gym
    @Environment(FoodStore.self) private var food
    let month: Date

    var body: some View {
        ScrollView {
            if let report = MonthlyReport(monthOf: month, sessions: gym.sessionSummaries) {
                content(report)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
            } else {
                EmptyStateView(symbol: "calendar", title: "No workouts", message: "There are no workouts in this month.")
            }
        }
        .screenBackground()
        .navigationTitle(month.formatted(.dateTime.month(.wide).year()))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let report = MonthlyReport(monthOf: month, sessions: gym.sessionSummaries) {
                ShareLink(item: shareText(report))
            }
        }
    }

    private func content(_ report: MonthlyReport) -> some View {
        let now = report.totals
        let before = report.previous
        // A month still running is only behind because it isn't over, so falls aren't shown.
        let unfinished = report.month.end > .now
        func change(_ value: Double) -> Double { unfinished ? max(value, 0) : value }

        return VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                RecapTile(label: "Workouts", value: "\(now.workouts)", change: change(Double(now.workouts - before.workouts))) { "\(Int($0))" }
                RecapTile(label: "Time", value: Fmt.duration(now.duration), change: change(now.duration - before.duration)) { Fmt.duration($0) }
                RecapTile(label: "Volume", value: Fmt.volume(now.volume), change: change(now.volume - before.volume)) { Fmt.volume($0) }
                RecapTile(label: "Sets", value: "\(now.sets)", change: change(Double(now.sets - before.sets))) { "\(Int($0))" }
                RecapTile(label: "Records", value: "\(now.records)", change: change(Double(now.records - before.records))) { "\(Int($0))" }
                RecapTile(label: "Active days", value: "\(report.activeDays)", change: 0) { "\(Int($0))" }
            }

            if !report.improvements.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Stronger this month").display(16)
                    ForEach(report.improvements) { improvement in
                        HStack(alignment: .firstTextBaseline) {
                            Text(gym.name(of: improvement.exerciseID)).font(Typo.body(14, .semibold)).lineLimit(2)
                            Spacer()
                            Text("+\(Fmt.mass(improvement.change))")
                                .font(Typo.display(19))
                                .foregroundStyle(Theme.good)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Text("Estimated one-rep max against your best before this month.")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                }
                .card(padding: 14, cornerRadius: 20)
            }

            NutritionPeriodCard(period: NutritionPeriod(diary: food.diary, days: DayKey.days(in: report.month), today: food.today), previous: nil)

            VStack(alignment: .leading, spacing: 10) {
                Text("Muscles").display(16)
                MuscleVolumeCard(weeklySets: gym.weeklyMuscleSets(in: report.month), caption: "Average working sets per week")
            }
            .card(padding: 14, cornerRadius: 20)
        }
    }

    private func shareText(_ report: MonthlyReport) -> String {
        let now = report.totals
        var lines = [
            "My \(month.formatted(.dateTime.month(.wide))) with Overlo4d",
            "\(now.workouts) workouts · \(Fmt.duration(now.duration)) · \(Fmt.volume(now.volume))",
        ]
        if now.records > 0 { lines.append("\(now.records) records") }
        return lines.joined(separator: "\n")
    }
}

/// Food over a week or month, hidden when nothing was logged.
struct NutritionPeriodCard: View {
    let period: NutritionPeriod?
    /// The stretch before, to compare with.
    let previous: NutritionPeriod?

    var body: some View {
        if let period {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Food").display(16)
                    Spacer()
                    Text("\(period.loggedDays) \(period.loggedDays == 1 ? "day" : "days") logged")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                }
                row("Calories a day", "\(Fmt.kcal(period.kcal)) of \(Fmt.kcal(period.goalKcal))")
                row("Protein a day", "\(Fmt.grams(period.protein)) of \(Fmt.grams(period.goalProtein))")
                row("Protein goal reached", "\(period.proteinDaysHit) of \(period.loggedDays) days")
                row("Water goal reached", "\(period.waterDaysHit) \(period.waterDaysHit == 1 ? "day" : "days")")
                if let previous {
                    let change = period.protein - previous.protein
                    Text("Protein \(change >= 0 ? "up" : "down") \(Fmt.grams(abs(change))) a day on the week before.")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                }
            }
            .card(padding: 14, cornerRadius: 20)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(Typo.body(14))
            Spacer()
            Text(value).font(Typo.body(14, .semibold)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
