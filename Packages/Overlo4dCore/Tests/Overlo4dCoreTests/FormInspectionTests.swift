import Testing
@testable import Overlo4dCore

@Suite struct FormInspectionTests {
    @Test func startsOnTheWholeBodyInCorrectForm() {
        let inspection = FormInspection()
        #expect(inspection.mistakeID == nil)
        #expect(!inspection.showsWrongForm)
        #expect(inspection.focusedMuscle == 0)
    }

    @Test func choosingAMistakePlaysItAndChoosingItAgainLeaves() {
        var inspection = FormInspection()
        inspection.toggleMistake("flare")
        #expect(inspection.mistakeID == "flare")
        #expect(inspection.showsWrongForm)

        inspection.toggleMistake("flare")
        #expect(inspection == FormInspection())
    }

    @Test func choosingAnotherMistakeSwitchesToIt() {
        var inspection = FormInspection()
        inspection.toggleMistake("flare")
        inspection.toggleMistake("tempo")
        #expect(inspection.mistakeID == "tempo")
        #expect(inspection.showsWrongForm)
    }

    @Test func correctFormKeepsTheViewThenLeavesIt() {
        var inspection = FormInspection()
        inspection.toggleMistake("flare")

        inspection.showCorrectForm()
        #expect(inspection.mistakeID == "flare")
        #expect(!inspection.showsWrongForm)

        inspection.showCorrectForm()
        #expect(inspection.mistakeID == nil)
    }

    @Test func choosingTheMistakeWhileItsCorrectFormShowsPlaysItAgain() {
        var inspection = FormInspection()
        inspection.toggleMistake("flare")
        inspection.showCorrectForm()
        inspection.toggleMistake("flare")
        #expect(inspection.mistakeID == "flare")
        #expect(inspection.showsWrongForm)
    }

    @Test func wrongFormUsesTheChosenMistakeElseTheFirst() {
        var inspection = FormInspection()
        inspection.showWrongForm(firstMistakeID: "flare")
        #expect(inspection.mistakeID == "flare")

        inspection.toggleMistake("tempo")
        inspection.showCorrectForm()
        inspection.showWrongForm(firstMistakeID: "flare")
        #expect(inspection.mistakeID == "tempo")
        #expect(inspection.showsWrongForm)
    }

    @Test func wrongFormDoesNothingWithoutMistakes() {
        var inspection = FormInspection()
        inspection.showWrongForm(firstMistakeID: nil)
        #expect(inspection == FormInspection())
    }

    @Test func choosingTheFocusedMuscleAgainShowsAll() {
        var inspection = FormInspection()
        inspection.toggleMuscle(2)
        #expect(inspection.focusedMuscle == 2)
        inspection.toggleMuscle(1)
        #expect(inspection.focusedMuscle == 1)
        inspection.toggleMuscle(1)
        #expect(inspection.focusedMuscle == 0)
    }

    @Test func focusingAMuscleLeavesTheComparisonSoItShows() {
        var inspection = FormInspection()
        inspection.toggleMistake("flare")
        inspection.toggleMuscle(1)
        #expect(inspection.mistakeID == nil)
        #expect(!inspection.showsWrongForm)
        #expect(inspection.focusedMuscle == 1)
    }

    @Test func showingAllMusclesKeepsTheComparison() {
        var inspection = FormInspection()
        inspection.toggleMistake("flare")
        inspection.focus(muscle: 0)
        #expect(inspection.mistakeID == "flare")
        #expect(inspection.showsWrongForm)
    }
}
