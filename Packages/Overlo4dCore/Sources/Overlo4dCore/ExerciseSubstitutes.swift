import Foundation

/// Exercises that could stand in for another one, e.g. when the machine is taken.
public enum ExerciseSubstitutes {
    /// Same kind of sets (so the logged numbers still make sense) and at least one shared primary
    /// muscle, closest first.
    public static func suggestions(for exercise: ExerciseDef, in library: [ExerciseDef], limit: Int = 8) -> [ExerciseDef] {
        let primary = Set(exercise.primary)
        guard !primary.isEmpty else { return [] }
        let secondary = Set(exercise.secondary)
        let scored: [(exercise: ExerciseDef, score: Double)] = library.compactMap { candidate in
            guard candidate.id != exercise.id, candidate.kind == exercise.kind else { return nil }
            let shared = primary.intersection(candidate.primary)
            guard !shared.isEmpty else { return nil }
            // How alike the primary muscles are matters most; the rest only breaks ties.
            var score = 3 * Double(shared.count) / Double(primary.union(candidate.primary).count)
            if !secondary.isEmpty {
                score += Double(secondary.intersection(candidate.secondary).count) / Double(secondary.count)
            }
            if exercise.force != nil, candidate.force == exercise.force { score += 1 }
            if candidate.muscle == exercise.muscle { score += 0.5 }
            // Different equipment is likelier to be free.
            if candidate.equipment != exercise.equipment { score += 0.25 }
            return (candidate, score)
        }
        return scored
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.exercise.name < $1.exercise.name }
            .prefix(limit)
            .map(\.exercise)
    }
}
