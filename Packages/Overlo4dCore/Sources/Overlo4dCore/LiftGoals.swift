import Foundation

/// A weight to work up to on one exercise.
public struct LiftGoal: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var exerciseID: UUID
    public var targetKg: Double
    /// The heaviest lift when the goal was set, where progress is measured from.
    public var startKg: Double

    public init(id: UUID = UUID(), exerciseID: UUID, targetKg: Double, startKg: Double = 0) {
        self.id = id
        self.exerciseID = exerciseID
        self.targetKg = targetKg
        self.startKg = startKg
    }

    public func isReached(bestKg: Double) -> Bool { bestKg >= targetKg }

    /// Share of the way from the start to the target, 0...1.
    public func progress(bestKg: Double) -> Double {
        guard targetKg > startKg else { return isReached(bestKg: bestKg) ? 1 : 0 }
        return min(max((bestKg - startKg) / (targetKg - startKg), 0), 1)
    }
}
