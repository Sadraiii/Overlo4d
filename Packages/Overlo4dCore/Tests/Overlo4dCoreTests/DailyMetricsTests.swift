import Foundation
import Testing
@testable import Overlo4dCore

@Suite struct DailyMetricsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private let today = DayKey(rawValue: "2026-12-31")

    @Test func daysWithNothingRecordedStayEmpty() {
        let days = DailyMetrics.days(endingOn: today, count: 3, from: .init(), calendar: calendar)
        #expect(days.map(\.day.rawValue) == ["2026-12-29", "2026-12-30", "2026-12-31"])
        #expect(days.allSatisfy { $0.workouts == 0 && $0.kcal == nil && $0.sleep == nil && $0.waterGlasses == nil })
    }

    @Test func everySourceLandsOnItsDay() {
        let noon = today.date(calendar: calendar).addingTimeInterval(12 * 3600)
        let sets = [
            WorkoutSet(type: .warmup, weight: 40, reps: 5, isDone: true),
            WorkoutSet(weight: 100, reps: 5, isDone: true),
            WorkoutSet(weight: 100, reps: 5),
        ]
        var diary = FoodDiary()
        let food = Food.quick(Nutrients(kcal: 500, protein: 40), name: "Lunch")
        diary.log(FoodEntry(day: today, meal: .lunch, food: food, grams: 100))
        diary.water[today] = 3
        let sources = DailyMetrics.Sources(
            workouts: [Workout(name: "Push", startedAt: noon, exercises: [WorkoutExercise(exerciseID: UUID(), sets: sets)])],
            cardio: [CardioSession(activity: .run, start: noon, seconds: 1800)],
            diary: diary,
            nights: [SleepNight(day: today.date(calendar: calendar), bedtime: noon, wake: noon, asleep: 7 * 3600)],
            weights: [WeightPoint(day: today, kg: 80)]
        )

        let day = DailyMetrics.days(endingOn: today, count: 1, from: sources, calendar: calendar)[0]

        #expect(day.workouts == 1)
        #expect(day.sets == 1)
        #expect(day.volume == 700)
        #expect(day.cardioMinutes == 30)
        #expect(day.kcal == 500)
        #expect(day.protein == 40)
        #expect(day.waterGlasses == 3)
        #expect(day.sleep == TimeInterval(7 * 3600))
        #expect(day.weightKg == 80)
    }
}
