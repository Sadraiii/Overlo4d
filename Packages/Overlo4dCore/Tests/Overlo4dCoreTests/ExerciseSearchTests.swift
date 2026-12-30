import Testing
@testable import Overlo4dCore

struct ExerciseSearchTests {
    private func finds(_ query: String, _ name: String) -> Bool {
        ExerciseSearch.Query(query).matches([name])
    }

    @Test func wordsInAnyOrder() {
        #expect(finds("dumbbell bench", "Bench Press (Dumbbell)"))
        #expect(finds("curl dumbbell", "Bicep Curl (Dumbbell)"))
        #expect(!finds("cable bench", "Bench Press (Dumbbell)"))
    }

    @Test func ignoresPunctuationAndSpacing() {
        #expect(finds("pullup", "Pull-ups"))
        #expect(finds("skull crusher", "Skullcrusher (EZ Bar)"))
        #expect(finds("lat pull down", "Lat Pulldown (Cable)"))
    }

    @Test func spellsOutShortForms() {
        #expect(finds("rdl", "Romanian Deadlift (Barbell)"))
        #expect(finds("db bench", "Bench Press (Dumbbell)"))
        #expect(finds("pec deck", "Chest Fly (Machine)"))
    }

    @Test func emptyQueryMatchesEverything() {
        #expect(ExerciseSearch.Query("  - ").isEmpty)
        #expect(finds("", "Squat (Barbell)"))
    }

    @Test func searchesEveryTextGiven() {
        #expect(ExerciseSearch.Query("chest press").matches(["Push-ups", "Chest", "Press"]))
    }
}
