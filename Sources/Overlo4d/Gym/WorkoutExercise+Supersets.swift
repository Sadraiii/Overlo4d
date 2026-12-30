import Foundation
import Overlo4dCore

extension Array where Element == WorkoutExercise {
    var supersetIDs: [UUID?] { map(\.supersetID) }

    /// The exercise with the next set to do, taking turns inside a superset.
    var upNext: WorkoutExercise? {
        Supersets.upNext(
            in: supersetIDs,
            done: map { $0.sets.filter(\.isDone).count },
            remaining: map { $0.sets.filter { !$0.isDone }.count }
        ).map { self[$0] }
    }

    func supersetPosition(of id: WorkoutExercise.ID) -> Supersets.Position {
        guard let index = firstIndex(where: { $0.id == id }) else { return .none }
        return Supersets.position(at: index, in: supersetIDs)
    }

    /// "Superset A", "Giant set B" or "Circuit A" for a grouped exercise; nil when it stands alone.
    func groupLabel(of id: WorkoutExercise.ID) -> String? {
        guard let index = firstIndex(where: { $0.id == id }) else { return nil }
        let ids = supersetIDs
        let members = Supersets.members(of: index, in: ids)
        guard members.count > 1, let letter = Supersets.letters(ids)[index] else { return nil }
        return "\(Supersets.groupName(size: members.count)) \(letter)"
    }

    /// Clears superset links that no longer join two neighbouring exercises.
    mutating func normalizeSupersets() {
        let ids = Supersets.normalized(supersetIDs)
        for index in indices { self[index].supersetID = ids[index] }
    }

    /// Puts `other` in a superset with `anchor`, moving it next to the anchor's group.
    mutating func linkSuperset(_ anchor: WorkoutExercise.ID, with other: WorkoutExercise.ID) {
        guard let anchorIndex = firstIndex(where: { $0.id == anchor }),
              let otherIndex = firstIndex(where: { $0.id == other }) else { return }
        let result = Supersets.link(anchorIndex, with: otherIndex, in: supersetIDs)
        var reordered = result.order.map { self[$0] }
        for index in reordered.indices { reordered[index].supersetID = result.ids[index] }
        self = reordered
    }

    /// Takes an exercise out of its superset and places it just after the group.
    mutating func unlinkSuperset(_ id: WorkoutExercise.ID) {
        guard let index = firstIndex(where: { $0.id == id }), let group = self[index].supersetID else { return }
        var end = index
        while end + 1 < count, self[end + 1].supersetID == group { end += 1 }
        var exercise = remove(at: index)
        exercise.supersetID = nil
        insert(exercise, at: end)
        normalizeSupersets()
    }

    /// Exercises that `id` can join in a superset: every other exercise not already in its group.
    func supersetCandidates(for id: WorkoutExercise.ID) -> [WorkoutExercise] {
        let group = first { $0.id == id }?.supersetID
        return filter { $0.id != id && (group == nil || $0.supersetID != group) }
    }

    /// The same exercises with new superset IDs, so a copy doesn't share groups with the original.
    func withRenewedSupersets() -> [WorkoutExercise] {
        let ids = Supersets.renewed(supersetIDs)
        var copy = self
        for index in copy.indices { copy[index].supersetID = ids[index] }
        return copy
    }
}

extension [WorkoutExercise] {
    /// The rest to start once a set of the exercise at `index` has just been ticked off, or nil for
    /// none: inside a superset round, or before a drop set, the next set follows straight on.
    func restAfterSet(at index: Int) -> Int? {
        let ids = supersetIDs
        let next = Supersets.next(after: index, in: ids, remaining: map { $0.sets.filter { !$0.isDone }.count })
        guard Supersets.restsAfter(index: index, in: ids, next: next) else { return nil }
        if next == index, self[index].sets.first(where: { !$0.isDone })?.type == .drop { return nil }
        // The group's rest is set on its last exercise (the only one that shows it).
        return self[Supersets.members(of: index, in: ids).last ?? index].restSeconds
    }
}
