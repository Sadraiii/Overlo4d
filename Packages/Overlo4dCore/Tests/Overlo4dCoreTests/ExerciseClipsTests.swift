import Testing
@testable import Overlo4dCore

@Suite struct ExerciseClipsTests {
    @Test func builtInNamesFindTheirClipWhateverTheCase() {
        #expect(ExerciseClips.id(for: "Bench Press (Barbell)") == "barbell-bench-press")
        #expect(ExerciseClips.id(for: "bench press (barbell)") == "barbell-bench-press")
        #expect(ExerciseClips.id(for: "Curl (Kettlebell)") == "kettlebell-curl")
    }

    @Test func unknownExerciseHasNoClip() {
        #expect(ExerciseClips.id(for: "Bicep Curl (Machine)") == nil)
        #expect(ExerciseClips.id(for: "My own lift") == nil)
    }

    @Test func everyCatalogExerciseIsReachable() {
        // 680 catalog entries, less two that only repeat a built-in under another name.
        #expect(Set(ExerciseClips.byName.values).count == 678)
    }

    /// Imports match names by their words in any order, so two exercises must not share a set of words.
    @Test func noTwoNamesUseTheSameWords() {
        let words = ExerciseClips.byName.keys.map { Set(WorkoutImport.nameKey($0).split(separator: " ")) }
        #expect(Set(words).count == words.count)
    }
}
