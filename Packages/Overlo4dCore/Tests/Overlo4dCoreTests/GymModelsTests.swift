import Foundation
import Testing
@testable import Overlo4dCore

@Suite struct GymModelsTests {
    private func builtIn(_ name: String, key: String? = nil, kind: ExerciseKind = .weightReps) -> ExerciseDef {
        ExerciseDef(name: name, muscle: .chest, kind: kind, equipment: .barbell, primaryMuscles: [.chest], libraryKey: key)
    }

    /// The shape 0.34 wrote: plans under "routines", no library keys, unset optionals left out.
    @Test func dataSavedByTheCurrentReleaseDecodes() throws {
        let json = """
        {"exercises":[{"id":"6F1B8C1E-0000-4000-8000-000000000001","name":"Bench Press (Barbell)","muscle":"chest","kind":"weightReps","isCustom":false}],
         "workouts":[{"id":"6F1B8C1E-0000-4000-8000-000000000002","name":"Push","startedAt":0,"notes":"","exercises":[
            {"id":"6F1B8C1E-0000-4000-8000-000000000003","exerciseID":"6F1B8C1E-0000-4000-8000-000000000001","restSeconds":90,"notes":"",
             "sets":[{"id":"6F1B8C1E-0000-4000-8000-000000000004","type":"normal","weight":80,"reps":8,"isDone":true}]}]}],
         "routines":[{"id":"6F1B8C1E-0000-4000-8000-000000000005","name":"Push day","exercises":[]}]}
        """
        let data = try JSONDecoder().decode(GymData.self, from: Data(json.utf8))
        #expect(data.workouts.first?.volume == 640)
        #expect(data.plans.first?.name == "Push day")
        #expect(data.exercises.first?.libraryKey == nil)
    }

    @Test func mergeAddsKeysAndKeepsSavedIDs() {
        let saved = ExerciseDef(name: "bench press", muscle: .chest, kind: .weightReps)
        let merged = ExerciseMerge.merge(builtIns: [builtIn("Bench Press"), builtIn("Fly")], into: [saved])
        #expect(merged.map(\.name) == ["Bench Press", "Fly"])
        #expect(merged.map(\.libraryKey) == ["bench press", "fly"])
        #expect(merged[0].id == saved.id)
    }

    @Test func renamedBuiltInKeepsItsSavedID() {
        var saved = builtIn("Old Name")
        saved.libraryKey = "old name"
        let merged = ExerciseMerge.merge(builtIns: [builtIn("New Name", key: "old name")], into: [saved])
        #expect(merged.count == 1)
        #expect(merged[0].name == "New Name")
        #expect(merged[0].id == saved.id)
    }

    @Test func customExerciseStandsInWithoutAKey() {
        var custom = ExerciseDef(name: "Fly", muscle: .other, kind: .repsOnly, isCustom: true)
        custom.primaryMuscles = nil
        let merged = ExerciseMerge.merge(builtIns: [builtIn("Fly")], into: [custom])
        #expect(merged.count == 1)
        #expect(merged[0].libraryKey == nil)
        #expect(merged[0].kind == .repsOnly)
        #expect(merged[0].primary == [.chest])
    }

    @Test func mergingTwiceChangesNothing() {
        let builtIns = [builtIn("Bench Press"), builtIn("Plank", kind: .duration)]
        let once = ExerciseMerge.merge(builtIns: builtIns, into: [])
        #expect(ExerciseMerge.merge(builtIns: builtIns, into: once) == once)
    }
}
