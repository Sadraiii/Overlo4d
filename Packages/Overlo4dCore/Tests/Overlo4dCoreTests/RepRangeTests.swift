import Testing
@testable import Overlo4dCore

struct RepRangeTests {
    private let range = Progression.RepRange(low: 8, high: 12)

    private func suggest(_ sessions: [[Progression.PastSet]]) -> Progression.Suggestion? {
        Progression.suggest(sessions: sessions, targetReps: nil, range: range, step: 2.5)
    }

    private func sets(_ weight: Double, _ reps: Int...) -> [Progression.PastSet] {
        reps.map { Progression.PastSet(weight: weight, reps: $0) }
    }

    @Test func addsRepsUntilEverySetReachesTheTop() {
        let suggestion = suggest([sets(40, 10, 9, 9)])
        #expect(suggestion?.action == .addReps)
        #expect(suggestion?.weight == 40)
        #expect(suggestion?.reps == 10)
    }

    @Test func goesHeavierAtTheTopAndStartsAgainAtTheBottom() {
        let suggestion = suggest([sets(40, 12, 12, 12)])
        #expect(suggestion?.action == .increase)
        #expect(suggestion?.weight == 42.5)
        #expect(suggestion?.reps == 8)
    }

    @Test func aimsForTheBottomWhenBelowIt() {
        #expect(suggest([sets(40, 6, 5)])?.reps == 8)
    }

    @Test func deloadsAfterThreeStuckSessions() {
        let stuck = sets(40, 9, 9)
        let suggestion = suggest([stuck, stuck, stuck])
        #expect(suggestion?.action == .deload)
        #expect(suggestion?.reps == 8)
    }

    @Test func ordersReversedBounds() {
        #expect(Progression.RepRange(low: 12, high: 8) == range)
    }
}
