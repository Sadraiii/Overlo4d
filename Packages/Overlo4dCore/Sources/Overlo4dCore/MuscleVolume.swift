import Foundation

/// The one rule for how many sets each muscle got, shared by everything that reports it:
/// - A set counts once it is ticked done. Warm-ups never count; drop and failure sets do.
/// - Cardio is not a hard set, so it adds nothing.
/// - A set counts fully for the exercise's primary muscles and half for its secondary ones.
///   Stabilisers get nothing.
public enum MuscleVolume {
    public static let secondaryShare = 0.5

    public struct LoggedSet: Sendable, Equatable {
        public let isWarmUp: Bool
        public let isDone: Bool

        public init(isWarmUp: Bool, isDone: Bool) {
            self.isWarmUp = isWarmUp
            self.isDone = isDone
        }
    }

    /// One exercise of a workout: the muscles it trains and how many of its sets count.
    public struct Work<Muscle: Hashable & Sendable>: Sendable {
        public let primary: [Muscle]
        public let secondary: [Muscle]
        public let sets: Int

        public init(primary: [Muscle], secondary: [Muscle], sets: Int) {
            self.primary = primary
            self.secondary = secondary
            self.sets = sets
        }
    }

    public static func workingSets(_ sets: [LoggedSet], isCardio: Bool) -> Int {
        isCardio ? 0 : sets.filter { $0.isDone && !$0.isWarmUp }.count
    }

    /// Sets per muscle. Muscles that got none are left out.
    public static func totals<Muscle>(_ work: [Work<Muscle>]) -> [Muscle: Double] {
        var totals: [Muscle: Double] = [:]
        for item in work where item.sets > 0 {
            // A muscle listed twice (a custom exercise can) counts once, at its stronger role.
            let primary = Set(item.primary)
            for muscle in primary { totals[muscle, default: 0] += Double(item.sets) }
            for muscle in Set(item.secondary).subtracting(primary) {
                totals[muscle, default: 0] += Double(item.sets) * secondaryShare
            }
        }
        return totals
    }

    /// Totals gathered over `duration`, as an average week. Less than a week isn't scaled up.
    public static func perWeek<Muscle>(_ totals: [Muscle: Double], over duration: TimeInterval) -> [Muscle: Double] {
        // Whole days, so a week that is an hour longer or shorter (clocks changing) is still one
        // week and 10 sets don't turn into 9.9.
        let weeks = max((duration / 86_400).rounded() / 7, 1)
        return totals.mapValues { $0 / weeks }
    }

    /// "1 set", "0.5 sets", "12 sets".
    public static func setsText(_ sets: Double, locale: Locale = .current) -> String {
        let number = sets.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
        return sets == 1 ? "\(number) set" : "\(number) sets"
    }
}
