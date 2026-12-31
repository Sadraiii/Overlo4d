import Foundation
import Testing
@testable import Overlo4dCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private let today = DayKey(rawValue: "2026-03-10")

private func food(protein: Double = 10, kcal: Double = 100) -> Food {
    Food(name: "Test", per100: Nutrients(kcal: kcal, protein: protein), source: .custom)
}

private func entry(_ day: DayKey, grams: Double = 100, meal: Meal = .lunch, protein: Double = 10, kcal: Double = 100) -> FoodEntry {
    FoodEntry(day: day, meal: meal, food: food(protein: protein, kcal: kcal), grams: grams)
}

private func exercise(_ name: String, primary: [Muscle], equipment: Equipment, kind: ExerciseKind = .weightReps) -> ExerciseDef {
    ExerciseDef(name: name, muscle: .chest, kind: kind, equipment: equipment, primaryMuscles: primary)
}

@Suite struct SubstituteTests {
    @Test func ranksSharedMusclesAndSkipsOtherKinds() {
        let bench = exercise("Bench", primary: [.chest], equipment: .barbell)
        let dumbbell = exercise("Dumbbell press", primary: [.chest], equipment: .dumbbell)
        let mixed = exercise("Dip", primary: [.chest, .triceps], equipment: .bodyweight)
        let pushUp = exercise("Push-up", primary: [.chest], equipment: .bodyweight, kind: .repsOnly)
        let curl = exercise("Curl", primary: [.biceps], equipment: .dumbbell)
        let result = ExerciseSubstitutes.suggestions(for: bench, in: [bench, mixed, curl, pushUp, dumbbell])
        #expect(result.map(\.name) == ["Dumbbell press", "Dip"])
    }
}

@Suite struct DayGoalTests {
    private func diary() -> FoodDiary {
        var diary = FoodDiary()
        diary.customKcal = 2000
        return diary
    }

    @Test func trainingDaysUseTheirOwnCalories() {
        var diary = diary()
        diary.trainingKcal = 2400
        diary.trainingDays = [today]
        #expect(diary.goal(for: today, today: today).kcal == 2400)
        #expect(diary.goal(for: today.adding(days: 1), today: today).kcal == 2000)
    }

    @Test func finishedDaysKeepTheGoalTheyHad() {
        var diary = diary()
        diary.stampGoal(today: today.adding(days: -1))
        diary.customKcal = 2500
        #expect(diary.goal(for: today.adding(days: -1), today: today).kcal == 2000)
        #expect(diary.goal(for: today, today: today).kcal == 2500)
    }

    @Test func nothingIsStampedWithoutAGoal() {
        var diary = FoodDiary()
        diary.stampGoal(today: today)
        #expect(diary.dayGoals.isEmpty)
    }

    @Test func newFieldsSurviveSavingAndOldFilesStillLoad() throws {
        var diary = diary()
        diary.trainingKcal = 2400
        diary.stampGoal(today: today)
        diary.save(HomeRecipe(name: "Oats", items: [.init(food: food(), grams: 80)], servings: 2))
        let decoded = try JSONDecoder().decode(FoodDiary.self, from: JSONEncoder().encode(diary))
        #expect(decoded == diary)
        let old = try JSONDecoder().decode(FoodDiary.self, from: Data("{}".utf8))
        #expect(old.trainingKcal == nil && old.recipes.isEmpty && old.dayGoals.isEmpty)
    }
}

@Suite struct RecipeAndMealTests {
    @Test func recipeFoodHoldsOneServing() throws {
        let recipe = HomeRecipe(name: "Bowl", items: [.init(food: food(kcal: 200), grams: 300), .init(food: food(kcal: 100), grams: 100)], servings: 4)
        let made = try #require(recipe.food)
        #expect(made.servingGrams == 100)
        #expect(abs(made.nutrients(grams: 100).kcal - 175) < 0.001)
        #expect(HomeRecipe(name: "Empty").food == nil)
    }

    @Test func editingAndDeletingARecipeUpdatesRecents() {
        var diary = FoodDiary()
        var recipe = HomeRecipe(name: "Bowl", items: [.init(food: food(), grams: 100)])
        diary.save(recipe)
        diary.remember(recipe.food!)
        recipe.name = "Big bowl"
        diary.save(recipe)
        #expect(diary.recents.first?.name == "Big bowl")
        diary.deleteRecipe(recipe.id)
        #expect(diary.recipes.isEmpty && diary.recents.isEmpty)
    }

    @Test func savedMealsCanBeRenamedAndEmptiedAway() {
        var diary = FoodDiary()
        diary.log(entry(today))
        var meal = diary.saveMeal(named: "Usual", from: .lunch, on: today)!
        meal.name = "  "
        meal.items[0].grams = 250
        diary.update(meal)
        #expect(diary.savedMeals[0].name == "Usual" && diary.savedMeals[0].items[0].grams == 250)
        meal.items = []
        diary.update(meal)
        #expect(diary.savedMeals.isEmpty)
    }

    @Test func daysWithAMealAreNewestFirst() {
        var diary = FoodDiary()
        diary.log(entry(today.adding(days: -3)))
        diary.log(entry(today.adding(days: -1)))
        diary.log(entry(today.adding(days: -1), meal: .dinner))
        diary.log(entry(today))
        #expect(diary.days(with: .lunch, excluding: today) == [today.adding(days: -1), today.adding(days: -3)])
    }

    @Test func proteinAndWaterStreaksIgnoreAnUnfinishedToday() {
        var diary = FoodDiary()
        diary.customKcal = 2000
        let goal = diary.goal.protein
        for back in 1...2 { diary.log(entry(today.adding(days: -back), protein: goal)) }
        diary.water = [today.adding(days: -1): diary.waterGoal]
        #expect(diary.proteinStreak(today: today) == 2)
        #expect(diary.waterStreak(today: today) == 1)
    }

    @Test func nutritionPeriodLeavesTodayOut() throws {
        var diary = FoodDiary()
        diary.customKcal = 2000
        diary.log(entry(today.adding(days: -1), kcal: 1800))
        diary.log(entry(today, kcal: 500))
        let period = try #require(NutritionPeriod(diary: diary, days: [today.adding(days: -1), today], today: today))
        #expect(period.loggedDays == 1 && period.kcal == 1800)
        #expect(NutritionPeriod(diary: diary, days: [today], today: today) == nil)
    }
}

@Suite struct DashboardTests {
    private func days(_ kcal: [Double?]) -> [DailyMetrics] {
        kcal.enumerated().map { offset, value in
            var metrics = DailyMetrics(day: today.adding(days: offset - kcal.count + 1, calendar: utc))
            metrics.kcal = value
            return metrics
        }
    }

    @Test func averagesSkipGapsAndTheUnfinishedDay() {
        let summary = MetricSummary(metric: .calories, days: days([1000, 2000, 3000, nil, 2000, 100]), today: today)
        #expect(summary.previousAverage == 2000)
        #expect(summary.average == 2000)
        #expect(summary.change == 0)
        #expect(summary.points.count == 2)
    }

    @Test func noDataGivesNoAverage() {
        let summary = MetricSummary(metric: .calories, days: days([nil, nil]), today: today)
        #expect(summary.average == nil && summary.change == nil && summary.points.isEmpty)
    }

    @Test func layoutRoundTripsAndToleratesUnknownMetrics() {
        var layout = DashboardLayout.standard
        layout.hidden = [.steps]
        layout.order.swapAt(0, 1)
        #expect(DashboardLayout.decode(layout.encoded) == layout)
        let partial = DashboardLayout.decode(#"{"order":["sleep","future"],"hidden":["future"]}"#)
        #expect(partial.order.first == .sleep && partial.order.count == DashboardMetric.allCases.count && partial.hidden.isEmpty)
        #expect(DashboardLayout.decode("junk") == .standard)
    }
}

@Suite struct GoalAndMonthTests {
    @Test func goalProgressRunsFromTheStartingLift() {
        let goal = LiftGoal(exerciseID: UUID(), targetKg: 100, startKg: 80)
        #expect(goal.progress(bestKg: 90) == 0.5)
        #expect(goal.progress(bestKg: 70) == 0)
        #expect(goal.isReached(bestKg: 100))
    }

    @Test func monthlyReportComparesWithEarlierMonths() throws {
        let lift = UUID()
        func session(_ day: String, best: Double) -> SessionSummary {
            SessionSummary(start: DayKey(rawValue: day).date(calendar: utc), duration: 3600, volume: 1000, sets: 10, records: 0, bestOneRepMax: [lift: best])
        }
        let sessions = [session("2026-02-05", best: 100), session("2026-03-02", best: 105), session("2026-03-02", best: 103)]
        let date = DayKey(rawValue: "2026-03-15").date(calendar: utc)
        let report = try #require(MonthlyReport(monthOf: date, sessions: sessions, calendar: utc))
        #expect(report.totals.workouts == 2 && report.previous.workouts == 1 && report.activeDays == 1)
        #expect(report.improvements.map(\.change) == [5])
        #expect(MonthlyReport.months(with: sessions, calendar: utc).count == 2)
        #expect(MonthlyReport(monthOf: DayKey(rawValue: "2026-01-15").date(calendar: utc), sessions: sessions, calendar: utc) == nil)
    }
}
