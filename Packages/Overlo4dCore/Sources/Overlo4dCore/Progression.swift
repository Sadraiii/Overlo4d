import Foundation

/// What to load next time on a weight-and-reps exercise, from the last few sessions.
public enum Progression {
    /// One working set (not a warm-up) with weight on it.
    public struct PastSet: Sendable, Equatable {
        public let weight: Double
        public let reps: Int
        public let rpe: Double?

        public init(weight: Double, reps: Int, rpe: Double? = nil) {
            self.weight = weight
            self.reps = reps
            self.rpe = rpe
        }
    }

    public enum Action: String, Sendable, Equatable {
        /// Every set reached the target: go heavier.
        case increase
        /// Same weight, more reps.
        case addReps
        /// Same weight and reps once more (it was a maximal effort).
        case hold
        /// Stuck for several sessions: go lighter and build back up.
        case deload
    }

    /// Reps to work through at one weight before going heavier, e.g. 8 to 12.
    public struct RepRange: Codable, Sendable, Hashable {
        public let low: Int
        public let high: Int

        public init(low: Int, high: Int) {
            self.low = min(low, high)
            self.high = max(low, high)
        }

        public static let choices = [RepRange(low: 5, high: 8), RepRange(low: 8, high: 12), RepRange(low: 10, high: 15), RepRange(low: 12, high: 20)]

        public var label: String { "\(low)–\(high)" }
    }

    public struct Suggestion: Sendable, Equatable {
        public let weight: Double
        /// Reps to aim for on each set.
        public let reps: Int
        public let action: Action
        /// One short sentence saying why.
        public let reason: String

        public init(weight: Double, reps: Int, action: Action, reason: String) {
            self.weight = weight
            self.reps = reps
            self.action = action
            self.reason = reason
        }
    }

    /// The smallest sensible jump for the equipment: 2.5 kg on bars and stacks (5 kg on heavy
    /// machines), 2 kg on dumbbells and kettlebells (1 kg while they are light).
    public static func step(equipment: String?, weight: Double) -> Double {
        switch equipment {
        case "dumbbell", "kettlebell": weight < 10 ? 1 : 2
        case "machine": weight >= 100 ? 5 : 2.5
        case "band", "bodyweight": 1
        default: 2.5
        }
    }

    /// The same idea in the lifter's unit, in kilograms: 5 lb on bars and stacks (10 lb on heavy
    /// machines), 5 lb on dumbbells (2.5 lb while they are light).
    public static func step(equipment: String?, weight: Double, unit: WeightUnit) -> Double {
        guard unit == .lb else { return step(equipment: equipment, weight: weight) }
        let pounds = unit.fromKg(weight)
        let jump: Double = switch equipment {
        case "dumbbell", "kettlebell": pounds < 20 ? 2.5 : 5
        case "machine": pounds >= 220 ? 10 : 5
        case "band", "bodyweight": 2.5
        default: 5
        }
        return unit.toKg(jump)
    }

    /// - Parameters:
    ///   - sessions: working sets of each past session, newest first.
    ///   - targetReps: the reps planned today, or nil to use last time's first set.
    ///   - range: when set, reps climb through it at one weight and `targetReps` is ignored.
    ///   - step: the jump to add when going heavier, in kg.
    ///   - unit: the unit weights are named in.
    public static func suggest(
        sessions: [[PastSet]], targetReps: Int?, range: RepRange? = nil, step: Double = 2.5, unit: WeightUnit = .kg
    ) -> Suggestion? {
        let history = sessions.map { $0.filter { $0.weight > 0 && $0.reps > 0 } }.filter { !$0.isEmpty }
        guard let last = history.first, let top = last.map(\.weight).max() else { return nil }
        let atTop = last.filter { abs($0.weight - top) < 0.01 }
        // With a range, weight goes on once every set reaches its top.
        let target = max(range?.high ?? targetReps ?? last.first?.reps ?? 0, 0)
        guard target > 0 else { return nil }
        let hitAll = atTop.allSatisfy { $0.reps >= target }

        if hitAll {
            // A grinder that only just made it is repeated before weight goes on.
            let maximal = atTop.contains { ($0.rpe ?? 0) >= 10 } && atTop.contains { $0.reps == target }
            if maximal {
                return Suggestion(weight: top, reps: target, action: .hold, reason: "You hit \(target) reps at max effort. Own it once more before adding weight.")
            }
            return Suggestion(weight: top + step, reps: range?.low ?? target, action: .increase, reason: "Every set reached \(target) reps last time.")
        }

        if isStalled(history, target: target) {
            let lighter = max(step, ((top * 0.9) / step).rounded() * step)
            if lighter < top {
                return Suggestion(weight: lighter, reps: range?.low ?? target, action: .deload, reason: "Three sessions at \(unit.text(top)) without progress. Drop 10% and build back up.")
            }
        }

        if let range {
            let fewest = atTop.map(\.reps).min() ?? 0
            let aim = min(range.high, max(range.low, fewest + 1))
            return Suggestion(weight: top, reps: aim, action: .addReps, reason: "Same weight, more reps. Add weight once every set reaches \(range.high).")
        }

        let short = atTop.filter { $0.reps < target }.count
        let reason = short == 1 ? "One set fell short of \(target) reps. Same weight, get them all." : "\(short) sets fell short of \(target) reps. Same weight, get them all."
        return Suggestion(weight: top, reps: target, action: .addReps, reason: reason)
    }

    /// Three sessions in a row at the same top weight, none reaching the target on every set, and no
    /// more total reps at that weight in the newest than in the oldest of the three.
    static func isStalled(_ history: [[PastSet]], target: Int) -> Bool {
        guard history.count >= 3 else { return false }
        let recent = Array(history.prefix(3))
        let tops = recent.compactMap { $0.map(\.weight).max() }
        guard tops.count == 3, Set(tops).count == 1, let top = tops.first else { return false }
        let reps = recent.map { session in session.filter { $0.weight == top }.reduce(0) { $0 + $1.reps } }
        let missed = recent.allSatisfy { session in session.filter { $0.weight == top }.contains { $0.reps < target } }
        return missed && reps[0] <= reps[2]
    }
}

/// Lines up today's sets with last time's, so set 1 is compared with last time's first working set
/// even when the number of warm-ups differs.
public enum PreviousSets {
    /// For each of today's sets, the index of the matching set from last time: the n-th warm-up
    /// pairs with the n-th warm-up, and the n-th other set with the n-th other set.
    public static func match(current: [Bool], previous: [Bool]) -> [Int?] {
        let warm = previous.indices.filter { previous[$0] }
        let work = previous.indices.filter { !previous[$0] }
        var warmSeen = 0, workSeen = 0
        return current.map { isWarmUp in
            if isWarmUp {
                defer { warmSeen += 1 }
                return warmSeen < warm.count ? warm[warmSeen] : nil
            }
            defer { workSeen += 1 }
            return workSeen < work.count ? work[workSeen] : nil
        }
    }
}
