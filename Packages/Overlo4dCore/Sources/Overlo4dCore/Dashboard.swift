import Foundation

/// The things the Health page can chart.
public enum DashboardMetric: String, CaseIterable, Identifiable, Sendable {
    case training, calories, protein, water, sleep, weight, steps, activeEnergy

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .training: "Training"
        case .calories: "Calories"
        case .protein: "Protein"
        case .water: "Water"
        case .sleep: "Sleep"
        case .weight: "Body weight"
        case .steps: "Steps"
        case .activeEnergy: "Active energy"
        }
    }

    /// The day's value: kg for weight, hours for sleep, sets for training. Nil when nothing was recorded.
    public func value(_ day: DailyMetrics) -> Double? {
        switch self {
        case .training: day.workouts > 0 ? Double(day.sets) : nil
        case .calories: day.kcal
        case .protein: day.protein
        case .water: day.waterGlasses.map(Double.init)
        case .sleep: day.sleep.map { $0 / 3600 }
        case .weight: day.weightKg
        case .steps: day.steps
        case .activeEnergy: day.activeEnergy
        }
    }

    /// Whether today's figure is still growing, so it would drag an average down.
    var buildsUpOverTheDay: Bool {
        switch self {
        case .calories, .protein, .water, .steps, .activeEnergy: true
        case .training, .sleep, .weight: false
        }
    }
}

/// One metric over a stretch of days, against the stretch of the same length before it.
public struct MetricSummary: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public let day: DayKey
        public let value: Double
    }

    /// Days with something recorded, oldest first.
    public let points: [Point]
    /// Average over the days with a value, leaving out an unfinished today.
    public let average: Double?
    public let previousAverage: Double?

    /// Change from the previous stretch. Nil unless both have data.
    public var change: Double? {
        guard let average, let previousAverage else { return nil }
        return average - previousAverage
    }

    /// `days` must hold both stretches, oldest first: the previous one then the current one.
    public init(metric: DashboardMetric, days: [DailyMetrics], today: DayKey) {
        let length = days.count / 2
        let current = days.suffix(length)
        let previous = days.prefix(days.count - length)
        points = current.compactMap { day in metric.value(day).map { Point(day: day.day, value: $0) } }
        func average(_ slice: ArraySlice<DailyMetrics>) -> Double? {
            let values = slice.filter { !(metric.buildsUpOverTheDay && $0.day == today) }.compactMap { metric.value($0) }
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }
        self.average = average(current)
        previousAverage = average(previous)
    }
}

/// Which metrics the Health page shows, and in what order.
public struct DashboardLayout: Equatable, Sendable {
    public var order: [DashboardMetric]
    public var hidden: Set<DashboardMetric>

    public static let standard = DashboardLayout(order: DashboardMetric.allCases, hidden: [])

    public init(order: [DashboardMetric], hidden: Set<DashboardMetric>) {
        self.order = order
        self.hidden = hidden
    }

    public var visible: [DashboardMetric] { order.filter { !hidden.contains($0) } }

    private struct Stored: Codable {
        var order: [String]
        var hidden: [String]
    }

    /// Reads a stored layout. Unknown metrics are dropped and ones added since are appended;
    /// anything unreadable gives the standard one.
    public static func decode(_ string: String) -> DashboardLayout {
        guard let stored = try? JSONDecoder().decode(Stored.self, from: Data(string.utf8)) else { return .standard }
        var order = stored.order.compactMap(DashboardMetric.init)
        order += DashboardMetric.allCases.filter { !order.contains($0) }
        return DashboardLayout(order: order, hidden: Set(stored.hidden.compactMap(DashboardMetric.init)))
    }

    public var encoded: String {
        let stored = Stored(order: order.map(\.rawValue), hidden: hidden.map(\.rawValue).sorted())
        return (try? JSONEncoder().encode(stored)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
}
