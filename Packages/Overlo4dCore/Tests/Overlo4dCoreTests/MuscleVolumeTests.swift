import Foundation
import Testing
@testable import Overlo4dCore

@Suite struct MuscleVolumeTests {
    private typealias Work = MuscleVolume.Work<String>

    private func set(warmUp: Bool = false, done: Bool = true) -> MuscleVolume.LoggedSet {
        .init(isWarmUp: warmUp, isDone: done)
    }

    @Test func onlyDoneWorkingSetsCount() {
        let sets = [set(warmUp: true), set(), set(), set(done: false), set(warmUp: true, done: false)]
        #expect(MuscleVolume.workingSets(sets, isCardio: false) == 2)
    }

    @Test func cardioAddsNoSets() {
        #expect(MuscleVolume.workingSets([set(), set()], isCardio: true) == 0)
    }

    @Test func secondaryMusclesGetHalfASet() {
        let totals = MuscleVolume.totals([
            Work(primary: ["chest"], secondary: ["triceps"], sets: 3),
            Work(primary: ["triceps"], secondary: [], sets: 2),
        ])
        #expect(totals == ["chest": 3, "triceps": 3.5])
    }

    @Test func aMuscleListedTwiceCountsOnceAtItsStrongerRole() {
        let totals = MuscleVolume.totals([Work(primary: ["abs", "abs"], secondary: ["abs", "lats", "lats"], sets: 4)])
        #expect(totals == ["abs": 4, "lats": 2])
    }

    @Test func musclesWithNoSetsAreLeftOut() {
        #expect(MuscleVolume.totals([Work(primary: ["quads"], secondary: ["glutes"], sets: 0)]).isEmpty)
    }

    @Test func weeklyAverageNeverScalesUpAShortSpan() {
        #expect(MuscleVolume.perWeek(["chest": 6], over: 2 * 86_400) == ["chest": 6])
        #expect(MuscleVolume.perWeek(["chest": 40], over: 28 * 86_400) == ["chest": 10])
    }

    @Test func aClockChangeDoesNotShrinkAWeek() {
        #expect(MuscleVolume.perWeek(["chest": 10], over: 7 * 86_400 + 3600) == ["chest": 10])
        #expect(MuscleVolume.perWeek(["chest": 10], over: 7 * 86_400 - 3600) == ["chest": 10])
    }

    @Test func setWording() {
        let locale = Locale(identifier: "en_US")
        #expect(MuscleVolume.setsText(1, locale: locale) == "1 set")
        #expect(MuscleVolume.setsText(0.5, locale: locale) == "0.5 sets")
        #expect(MuscleVolume.setsText(12, locale: locale) == "12 sets")
    }
}
