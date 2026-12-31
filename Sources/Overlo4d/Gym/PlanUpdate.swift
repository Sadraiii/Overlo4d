import Foundation
import Overlo4dCore

extension Plan {
    /// This plan changed to match how a workout started from it ended: its exercises, sets, weights,
    /// rests and supersets, including sets not ticked off. Nil when that changes nothing.
    func updated(toMatch workout: Workout) -> Plan? {
        var unused = exercises
        var result = self
        result.exercises = workout.exercises.map { done in
            let planned = unused.firstIndex { $0.exerciseID == done.exerciseID }.map { unused.remove(at: $0) }
            var exercise = done
            // Today's note stays with the workout; the plan keeps its own.
            exercise.notes = planned?.notes ?? ""
            exercise.sets = done.sets.enumerated().map { index, set in
                // A set left blank keeps what the plan asked for.
                if !set.hasValues, let planned, planned.sets.indices.contains(index) {
                    return planned.sets[index].copyForNewSet()
                }
                return set.copyForNewSet()
            }
            return exercise
        }
        return result.targets == targets ? nil : result
    }

    /// What the plan asks for, without the IDs that differ between copies.
    private var targets: [String] {
        let groups = exercises.map(\.supersetID)
        return exercises.map { exercise in
            let group = exercise.supersetID.flatMap { groups.firstIndex(of: $0) }
            let sets = exercise.sets.map { set in
                "\(set.type) \(set.weight ?? -1) \(set.reps ?? -1) \(set.seconds ?? -1) \(set.assistance ?? -1) \(set.meters ?? -1)"
            }
            return "\(exercise.exerciseID) \(exercise.restSeconds) \(exercise.repRange?.label ?? "") \(group ?? -1) \(sets)"
        }
    }
}
