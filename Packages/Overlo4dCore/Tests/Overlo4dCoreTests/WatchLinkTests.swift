import Foundation
import Testing
@testable import Overlo4dCore

private let plan = WatchPlan(id: UUID(), name: "Push", exercises: [
    WatchExercise(exerciseID: UUID(), name: "Bench", restSeconds: 120,
                  sets: [WatchSet(weight: 80, reps: 8, isDone: true), WatchSet(weight: 80, reps: 8), WatchSet(weight: 70, reps: 10)]),
    WatchExercise(exerciseID: UUID(), name: "Dips", restSeconds: 60, sets: [WatchSet(reps: 10)]),
])

struct WatchLinkTests {
    @Test func aNewSessionStartsWithNothingDone() {
        let session = WatchSession(plan: plan, startedAt: .now)
        #expect(session.setsDone == 0)
        #expect(session.setsTotal == 4)
    }

    @Test func tickingRestsUntilTheLastSet() {
        var session = WatchSession(plan: plan, startedAt: .now)
        #expect((0..<4).map { _ in session.tickNext() } == [120, 120, 120, nil])
        session.undoLast()
        #expect(session.next?.exercise == 1)
    }

    @Test func adjustingCarriesToLaterSetsWithTheSameValue() {
        var session = WatchSession(plan: plan, startedAt: .now)
        session.adjustNext(.weight, to: 82.5)
        #expect(session.exercises[0].sets.map(\.weight) == [82.5, 82.5, 70])
    }

    @Test func aSetWithNoPlannedValuesCanStillBeFilledIn() {
        let exercise = WatchExercise(exerciseID: UUID(), name: "Assisted pull-up", restSeconds: 60,
                                     sets: [WatchSet(), WatchSet()], kind: .assistedBodyweight)
        var session = WatchSession(plan: WatchPlan(id: UUID(), name: "Pull", exercises: [exercise]), startedAt: .now)
        #expect(exercise.fields(for: exercise.sets[0]) == [.assistance, .reps])
        session.adjustNext(.assistance, to: 20)
        session.adjustNext(.reps, to: 8)
        #expect(session.exercises[0].sets.map(\.assistance) == [20, 20])
        #expect(session.exercises[0].sets.map(\.reps) == [8, 8])
    }

    @Test func withoutAKindOnlyTheValuesPresentAreShown() {
        #expect(plan.exercises[1].fields(for: plan.exercises[1].sets[0]) == [.reps])
    }

    @Test func theUpNextPlanComesFirst() {
        let other = WatchPlan(id: UUID(), name: "Legs", exercises: [])
        let state = WatchState(plans: [plan, other], upNextID: other.id)
        #expect(state.orderedPlans.map(\.name) == ["Legs", "Push"])
    }

    @Test func messagesSurviveTheTrip() {
        let session = WatchSession(plan: plan, startedAt: Date(timeIntervalSince1970: 0))
        #expect(WatchMessage.session(from: WatchMessage.encode(session)) == session)
        #expect(WatchMessage.state(from: WatchMessage.encode(session)) == nil)
    }
}
