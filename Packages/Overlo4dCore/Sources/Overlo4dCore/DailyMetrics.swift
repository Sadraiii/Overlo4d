import Foundation

/// One day's numbers from every part of the app, so trends, widgets, reminders and reports all count
/// them the same way. A nil value means nothing was recorded, which is not the same as zero.
public struct DailyMetrics: Equatable, Sendable, Identifiable {
    public var id: DayKey { day }
    public let day: DayKey
    public var workouts = 0
    /// Ticked sets, warm-ups left out.
    public var sets = 0
    /// Kilograms × reps.
    public var volume: Double = 0
    public var cardioMinutes = 0
    public var kcal: Double?
    public var protein: Double?
    public var waterGlasses: Int?
    public var sleep: TimeInterval?
    public var weightKg: Double?
    /// From Apple Health.
    public var steps: Double?
    public var activeEnergy: Double?

    /// One day's activity as Apple Health has it.
    public struct Activity: Equatable, Sendable {
        public var steps: Double?
        public var activeEnergy: Double?

        public init(steps: Double? = nil, activeEnergy: Double? = nil) {
            self.steps = steps
            self.activeEnergy = activeEnergy
        }
    }

    public init(day: DayKey) {
        self.day = day
    }

    /// Everything the summary is built from. Callers fill in what they have.
    public struct Sources: Sendable {
        public var workouts: [Workout]
        public var cardio: [CardioSession]
        public var diary: FoodDiary
        public var nights: [SleepNight]
        public var weights: [WeightPoint]
        public var activity: [DayKey: Activity]

        public init(
            workouts: [Workout] = [], cardio: [CardioSession] = [], diary: FoodDiary = FoodDiary(),
            nights: [SleepNight] = [], weights: [WeightPoint] = [], activity: [DayKey: Activity] = [:]
        ) {
            self.workouts = workouts
            self.cardio = cardio
            self.diary = diary
            self.nights = nights
            self.weights = weights
            self.activity = activity
        }
    }

    /// The `count` days ending with `last`, oldest first. Workouts and cardio belong to the day they
    /// started, a night to the day it ended.
    public static func days(endingOn last: DayKey, count: Int, from sources: Sources, calendar: Calendar = .current) -> [DailyMetrics] {
        guard count > 0 else { return [] }
        let workouts = Dictionary(grouping: sources.workouts) { DayKey($0.startedAt, calendar: calendar) }
        let cardio = Dictionary(grouping: sources.cardio) { DayKey($0.start, calendar: calendar) }
        let food = Dictionary(grouping: sources.diary.entries, by: \.day)
        let sleep = Dictionary(sources.nights.map { (DayKey($0.day, calendar: calendar), $0.asleep) }, uniquingKeysWith: +)
        let weights = Dictionary(sources.weights.map { ($0.day, $0.kg) }, uniquingKeysWith: { _, later in later })

        return (0..<count).reversed().map { back in
            let day = last.adding(days: -back, calendar: calendar)
            var metrics = DailyMetrics(day: day)
            for workout in workouts[day] ?? [] {
                metrics.workouts += 1
                metrics.sets += workout.completedSets.filter { $0.type != .warmup }.count
                metrics.volume += workout.volume
            }
            metrics.cardioMinutes = (cardio[day] ?? []).reduce(0) { $0 + $1.seconds } / 60
            if let entries = food[day] {
                let total = entries.reduce(Nutrients.zero) { $0 + $1.nutrients }
                metrics.kcal = total.kcal
                metrics.protein = total.protein
            }
            metrics.waterGlasses = sources.diary.water[day]
            metrics.sleep = sleep[day]
            metrics.weightKg = weights[day]
            metrics.steps = sources.activity[day]?.steps
            metrics.activeEnergy = sources.activity[day]?.activeEnergy
            return metrics
        }
    }
}
