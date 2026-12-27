import Testing
@testable import Overlo4dCore

@Suite struct FormInspectionTests {
    @Test func startsOnTheWholeBodyInCorrectForm() {
        let inspection = FormInspection()
        #expect(inspection.mistakeID == nil)
        #expect(!inspection.showsWrongForm)
        #expect(inspection.focusedMuscle == 0)
    }

    @Test func aMistakePlaysFromItsPartOfTheBody() {
        var inspection = FormInspection()
        inspection.showMistake("flare")
        #expect(inspection.mistakeID == "flare")
        #expect(inspection.showsWrongForm)

        inspection.showMistake("tempo")
        #expect(inspection.mistakeID == "tempo")
    }

    @Test func theFixKeepsTheViewAndTheMistakeCanPlayAgain() {
        var inspection = FormInspection()
        inspection.showMistake("flare")

        inspection.showFix()
        #expect(inspection.mistakeID == "flare")
        #expect(!inspection.showsWrongForm)

        inspection.showMistake("flare")
        #expect(inspection.showsWrongForm)
    }

    @Test func goodFormGoesBackToTheWholeBody() {
        var inspection = FormInspection()
        inspection.showMistake("flare")
        inspection.showGoodForm()
        #expect(inspection == FormInspection())
    }

    @Test func focusingAMuscleLeavesTheComparisonSoItShows() {
        var inspection = FormInspection()
        inspection.showMistake("flare")
        inspection.focus(muscle: 1)
        #expect(inspection.mistakeID == nil)
        #expect(!inspection.showsWrongForm)
        #expect(inspection.focusedMuscle == 1)
    }

    @Test func showingAllMusclesKeepsTheComparison() {
        var inspection = FormInspection()
        inspection.showMistake("flare")
        inspection.focus(muscle: 0)
        #expect(inspection.mistakeID == "flare")
        #expect(inspection.showsWrongForm)
    }
}
