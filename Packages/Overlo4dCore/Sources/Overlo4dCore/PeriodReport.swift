import Foundation

/// How food and water went over some days, for the weekly recap and the monthly report.
public struct NutritionPeriod: Equatable, Sendable {
    public let loggedDays: Int
    public let kcal: Double
    public let goalKcal: Double
    public let protein: Double
    public let goalProtein: Double
    public let proteinDaysHit: Int
    public let waterDaysHit: Int

    /// Averages over the days with food logged. Nil when no day has any. Today is left out, because
    /// it isn't over.
    public init?(diary: FoodDiary, days: [DayKey], today: DayKey) {
        let finished = days.filter { $0 < today }
        let summaries = finished.map { diary.summary(for: $0, today: today) }.filter { !$0.byMeal.isEmpty }
        guard !summaries.isEmpty else { return nil }
        let count = Double(summaries.count)
        loggedDays = summaries.count
        kcal = summaries.reduce(0) { $0 + $1.eaten.kcal } / count
        goalKcal = summaries.reduce(0) { $0 + $1.goal.kcal } / count
        protein = summaries.reduce(0) { $0 + $1.eaten.protein } / count
        goalProtein = summaries.reduce(0) { $0 + $1.goal.protein } / count
        proteinDaysHit = summaries.filter { $0.eaten.protein >= $0.goal.protein * FoodDiary.proteinHitShare }.count
        waterDaysHit = finished.filter { diary.water[$0] ?? 0 >= diary.waterGoal }.count
    }
}

/// One calendar month of training against the month before.
public struct MonthlyReport: Equatable, Sendable {
    public struct Improvement: Equatable, Sendable, Identifiable {
        public var id: UUID { exerciseID }
        public let exerciseID: UUID
        /// Best estimated one-rep max before this month and in it, in kg.
        public let before: Double
        public let after: Double

        public var change: Double { after - before }
    }

    public let month: DateInterval
    public let totals: PeriodTotals
    public let previous: PeriodTotals
    /// Days with at least one workout.
    public let activeDays: Int
    /// Lifts whose best went up, biggest share first.
    public let improvements: [Improvement]

    private static let improvementLimit = 5

    /// Nil when the month holding `date` has no workouts.
    public init?(monthOf date: Date, sessions: [SessionSummary], calendar: Calendar = .current) {
        guard let month = calendar.dateInterval(of: .month, for: date),
              let before = calendar.date(byAdding: .month, value: -1, to: month.start)
        else { return nil }
        let inMonth = sessions.filter { $0.start >= month.start && $0.start < month.end }
        guard !inMonth.isEmpty else { return nil }
        self.month = month
        totals = PeriodTotals(inMonth)
        previous = PeriodTotals(sessions.filter { $0.start >= before && $0.start < month.start })
        activeDays = Set(inMonth.map { calendar.startOfDay(for: $0.start) }).count

        func bests(_ sessions: [SessionSummary]) -> [UUID: Double] {
            sessions.reduce(into: [:]) { result, session in
                result.merge(session.bestOneRepMax, uniquingKeysWith: max)
            }
        }
        let earlier = bests(sessions.filter { $0.start < month.start })
        improvements = bests(inMonth)
            .compactMap { id, after in
                guard let best = earlier[id], best > 0, after > best else { return nil }
                return Improvement(exerciseID: id, before: best, after: after)
            }
            .sorted { $0.change / $0.before > $1.change / $1.before }
            .prefix(Self.improvementLimit)
            .map { $0 }
    }

    /// The first day of every month with a workout, newest first.
    public static func months(with sessions: [SessionSummary], calendar: Calendar = .current) -> [Date] {
        Set(sessions.compactMap { calendar.dateInterval(of: .month, for: $0.start)?.start }).sorted(by: >)
    }
}
