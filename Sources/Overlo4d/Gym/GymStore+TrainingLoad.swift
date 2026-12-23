import Foundation
import Overlo4dCore

extension Muscle {
    /// Muscles the load check expects some direct work for.
    static let loadWatch: [Muscle] = [.chest, .lats, .upperBack, .sideDelts, .rearDelts, .biceps, .triceps, .quads, .hamstrings, .glutes]

    /// The label for a muscle key from Overlo4dCore.
    static func label(_ key: String) -> String {
        Muscle(rawValue: key)?.label ?? key
    }
}

extension GymStore {
    static let balancePairs = [
        BalancePair(
            name: "Push and pull",
            first: .init("Push", [Muscle.chest, .frontDelts, .triceps].map(\.rawValue)),
            second: .init("Pull", [Muscle.lats, .upperBack, .rearDelts, .biceps].map(\.rawValue))
        ),
        BalancePair(
            name: "Front and back of the thighs",
            first: .init("Quads", [Muscle.quads.rawValue]),
            second: .init("Hamstrings", [Muscle.hamstrings.rawValue])
        ),
    ]

    /// Every exercise in history with its muscles and working sets.
    var muscleWork: [MuscleWork] {
        workouts.flatMap { workout in
            workout.exercises.compactMap { item -> MuscleWork? in
                guard let def = exercise(item.exerciseID) else { return nil }
                return MuscleWork(
                    date: workout.startedAt,
                    primary: def.primary.map(\.rawValue),
                    secondary: def.secondary.map(\.rawValue),
                    sets: muscleVolumeWork(item, as: def).sets
                )
            }
        }
    }

    func loadReport(now: Date = .now) -> LoadReport {
        TrainingLoad.report(
            muscleWork,
            now: now,
            watch: Muscle.loadWatch.map(\.rawValue),
            pairs: Self.balancePairs
        )
    }
}

extension LoadFlag {
    var title: String {
        switch self {
        case .tooMuch(let muscle, let sets):
            "\(Muscle.label(muscle)): \(Self.format(sets)) sets in 7 days"
        case .spike(let muscle, let sets, let usual):
            "\(Muscle.label(muscle)): \(Self.format(sets)) sets, up from \(Self.format(usual))"
        case .shortRecovery(let muscle, let hours):
            "\(Muscle.label(muscle)) trained hard again after \(Int(hours.rounded())) h"
        case .imbalance(_, let more, let less, let ratio):
            ratio.isFinite
                ? "\(more) gets \(Self.format(ratio))× the work of \(less)"
                : "\(more) work but no \(less.lowercased())"
        case .neglected(let muscle, let days):
            days.map { "No \(Muscle.label(muscle).lowercased()) work in \($0) days" }
                ?? "No \(Muscle.label(muscle).lowercased()) work yet"
        }
    }

    var detail: String {
        switch self {
        case .tooMuch:
            "Past about 20 hard sets a week, a muscle usually stops recovering in time. Drop a few sets or an exercise."
        case .spike:
            "A sudden jump makes soreness and strain more likely. Add volume over a few weeks instead."
        case .shortRecovery:
            "Muscles need about 48 hours between hard sessions to recover and grow."
        case .imbalance(let pair, _, _, _):
            "Over the last 4 weeks (\(pair.lowercased())). Evening it out protects your joints and posture."
        case .neglected:
            "You've trained the rest of the body. Add an exercise for it so it keeps up."
        }
    }

    var symbol: String {
        switch severity {
        case 2: "exclamationmark.triangle.fill"
        case 1: "arrow.up.right"
        default: "lightbulb"
        }
    }

    private static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}
