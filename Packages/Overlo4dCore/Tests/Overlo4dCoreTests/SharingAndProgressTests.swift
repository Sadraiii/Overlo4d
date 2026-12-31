import Foundation
import Testing
@testable import Overlo4dCore

private let bench = ExerciseDef(name: "Bench Press (Barbell)", muscle: .chest, kind: .weightReps, libraryKey: "bench press (barbell)")
private let custom = ExerciseDef(name: "Sled Drag", muscle: .legs, kind: .weightReps, isCustom: true)

private func plan(_ exercises: [ExerciseDef]) -> Plan {
    let superset = UUID()
    return Plan(name: "Push", exercises: exercises.map {
        WorkoutExercise(exerciseID: $0.id, sets: [WorkoutSet(weight: 80, reps: 5, isDone: true, rpe: 8)], notes: "seat 4", supersetID: superset)
    })
}

@Suite struct RoutineShareTests {
    @Test func leavesLoadsAndNotesOutUnlessAsked() {
        let routine = RoutineShare.export(plans: [plan([bench])], library: [bench, custom], includesLoads: false)
        let exercise = routine.plans[0].exercises[0]
        #expect(exercise.sets[0].weight == nil)
        #expect(exercise.sets[0].rpe == nil)
        #expect(!exercise.sets[0].isDone)
        #expect(exercise.notes.isEmpty)
        #expect(routine.exercises == [bench])
        #expect(RoutineShare.export(plans: [plan([bench])], library: [bench], includesLoads: true).plans[0].exercises[0].sets[0].weight == 80)
    }

    @Test func importMatchesByKeyThenNameAndAddsTheRest() throws {
        let routine = RoutineShare.export(plans: [plan([bench, custom])], library: [bench, custom], includesLoads: true)
        let data = try RoutineShare.encode(routine)
        // The receiver's copy of the built-in has another ID and a new name, but the same key.
        var mine = bench
        mine.id = UUID()
        mine.name = "Flat Bench (Barbell)"
        let imported = RoutineShare.adapt(try RoutineShare.decode(data), to: [mine], startDate: .now) { _ in nil }

        let exercises = imported.plans[0].exercises
        #expect(exercises[0].exerciseID == mine.id)
        #expect(imported.newExercises.map(\.name) == ["Sled Drag"])
        #expect(imported.newExercises[0].isCustom)
        #expect(exercises[1].exerciseID == imported.newExercises[0].id)
        #expect(exercises[0].supersetID == exercises[1].supersetID)
        #expect(exercises[0].supersetID != routine.plans[0].exercises[0].supersetID)
        #expect(imported.plans[0].id != routine.plans[0].id)
    }

    @Test func programTakesTheReceiversTrainingMaxWhenNoneWasSent() throws {
        let program = ProgramTemplates.juggernaut(oneRepMaxes: [ProgramTemplates.squat: 200], start: .distantPast)
        let library = program.lifts.map { ExerciseDef(name: $0.exercise, muscle: .legs, kind: .weightReps) }
        let routine = RoutineShare.export(program: program, library: library, includesLoads: false)
        #expect(routine.program?.lifts.allSatisfy { $0.trainingMax == 0 } == true)

        let now = Date.now
        let imported = RoutineShare.adapt(try RoutineShare.decode(try RoutineShare.encode(routine)), to: library, startDate: now) { def in
            def.name == ProgramTemplates.squat ? 100 : nil
        }
        let adapted = try #require(imported.program)
        #expect(adapted.startDate == now)
        #expect(adapted.id != program.id)
        #expect(adapted.lift(ProgramTemplates.squat)?.trainingMax == 100)
        // No history for the others: an empty bar, to be raised in the editor.
        #expect(adapted.lifts.filter { $0.exercise != ProgramTemplates.squat }.allSatisfy { $0.trainingMax == 20 })
    }

    @Test func clampsNumbersThatWouldBreakTheApp() throws {
        var program = ProgramTemplates.juggernaut(oneRepMaxes: [:], start: .now)
        program.days[0].accessories = [.init(exercise: "Plank", sets: -4, reps: 5)]
        let routine = RoutineShare.export(program: program, library: [], includesLoads: true)
        let imported = RoutineShare.adapt(routine, to: [], startDate: .now) { _ in nil }
        #expect(imported.program?.days[0].accessories.first?.sets == 1)
    }

    @Test func refusesOtherFilesAndNewerVersions() throws {
        #expect(throws: RoutineShareError.notARoutine) { try RoutineShare.decode(Data("{}".utf8)) }
        #expect(throws: RoutineShareError.notARoutine) { try RoutineShare.decode(Data("hello".utf8)) }
        #expect(throws: RoutineShareError.newerVersion) {
            try RoutineShare.decode(Data(#"{"format":"overlo4d.routine","version":99}"#.utf8))
        }
        let empty = try RoutineShare.encode(RoutineShare.export(library: [], includesLoads: false))
        #expect(throws: RoutineShareError.empty) { try RoutineShare.decode(empty) }
    }

    @Test func importLinkRoundTrips() throws {
        let link = AppLink.importRoutine(payload: "abc-_123")
        #expect(AppLink.parse(try #require(link.url)) == link)
        #expect(AppLink.parse(try #require(URL(string: "overlo4d://import"))) == nil)
    }
}

@Suite struct ProgressAdditionsTests {
    @Test func programIsOverWhenFinishedOrStopped() {
        var program = ProgramTemplates.juggernaut(oneRepMaxes: [ProgramTemplates.squat: 100], start: .now)
        #expect(!program.isOver(logs: []))
        let all = program.weeks.indices.flatMap { week in program.days.indices.map { ProgramLog(week: week, day: $0) } }
        #expect(program.isOver(logs: all))
        program.endedAt = .now
        #expect(program.isOver(logs: []))
        #expect(program.trainingMaxChanges(logs: []).map(\.start) == program.lifts.map(\.trainingMax))
    }

    @Test func longestDayRunCountsConsecutiveDays() {
        let start = DayKey(.now)
        let days: Set<DayKey> = [start, start.adding(days: 1), start.adding(days: 2), start.adding(days: 5)]
        #expect(Streaks.longestDayRun(days) == 3)
        #expect(Streaks.longestDayRun([]) == 0)
    }

    @Test func habitMilestonesUseTheStreaks() {
        let milestone = Milestones.milestone(.waterStreak, MilestoneStats(waterStreak: 8))
        #expect(milestone.level == 2)
        #expect(milestone.next == 14)
    }

    @Test func plannedDeloadTakesOverOnItsDay() {
        let now = Date.now
        let yesterday = now.addingTimeInterval(-86_400)
        let tomorrow = now.addingTimeInterval(86_400)
        #expect(Deload.effectiveStart(started: nil, planned: tomorrow, now: now) == nil)
        #expect(Deload.effectiveStart(started: nil, planned: yesterday, now: now) == yesterday)
        #expect(Deload.effectiveStart(started: now, planned: yesterday, now: now) == now)
    }

    @Test func muscleRowsIncludeTargetsNotTrainedYet() {
        let rows = TrainingLoad.rows(sets: ["chest": 8], targets: ["chest": 12, "calves": 6])
        #expect(rows == [MuscleSetRow(muscle: "chest", sets: 8, target: 12), MuscleSetRow(muscle: "calves", sets: 0, target: 6)])
    }

    @Test func favoritesSurviveSavingAndOldFilesStillLoad() throws {
        var diary = FoodDiary()
        let food = Food(id: "x", name: "Skyr", per100: Nutrients(kcal: 60, carbs: 4, protein: 11, fat: 0), source: .custom)
        diary.toggleFavorite(food)
        let loaded = try JSONDecoder().decode(FoodDiary.self, from: JSONEncoder().encode(diary))
        #expect(loaded.isFavorite(food))
        diary.toggleFavorite(food)
        #expect(diary.favorites.isEmpty)
        #expect(try JSONDecoder().decode(FoodDiary.self, from: Data("{}".utf8)).favorites.isEmpty)
    }

    @Test func recoveryReminderIsSentOnceAndSkipsTrainingDays() {
        var preferences = ReminderPreferences()
        preferences.recoveryOn = true
        preferences.quietHoursOn = false
        var state = ReminderState()
        let now = Date.now
        state.recoveredAt = now.addingTimeInterval(3600)
        state.recoveringMuscles = ["Chest"]
        let planned = NotificationPlanner.plan(preferences, state: state, now: now, budget: 10)
        #expect(planned.map(\.kind) == [.recovery])
        state.recoveredAt = now.addingTimeInterval(-60)
        #expect(NotificationPlanner.plan(preferences, state: state, now: now, budget: 10).isEmpty)
    }
}
