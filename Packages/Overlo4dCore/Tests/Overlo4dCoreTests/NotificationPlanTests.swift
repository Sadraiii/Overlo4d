import Foundation
import Testing
@testable import Overlo4dCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
    calendar.firstWeekday = 2
    return calendar
}()

/// Monday 4 January 2027 at `hour`, plus `day` days.
private func date(day: Int = 0, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2027, month: 1, day: 4 + day, hour: hour, minute: minute))!
}

private func plan(_ preferences: ReminderPreferences, _ state: ReminderState, now: Date = date(6), budget: Int = 56) -> [PlannedNotification] {
    NotificationPlanner.plan(preferences, state: state, now: now, budget: budget, calendar: calendar)
}

private func plan(_ state: ReminderState, now: Date = date(6), budget: Int = 56) -> [PlannedNotification] {
    plan(.init(), state, now: now, budget: budget)
}

private func dates(_ planned: [PlannedNotification], _ kind: ReminderKind) -> [Date] {
    planned.filter { $0.kind == kind }.compactMap {
        if case .once(let date) = $0.trigger { date } else { nil }
    }
}

struct TrainingScheduleTests {
    @Test func keepsOneSlotPerValidWeekday() {
        let schedule = TrainingSchedule(slots: [
            .init(weekday: 4, minutes: 60), .init(weekday: 2, minutes: 120),
            .init(weekday: 4, minutes: 180), .init(weekday: 9, minutes: 1),
        ])
        #expect(schedule.slots == [.init(weekday: 2, minutes: 120), .init(weekday: 4, minutes: 180)])
    }

    @Test func groupsDaysSharingATimeAndPlan() {
        var schedule = TrainingSchedule(weekdays: [2, 4, 6], minutes: 1020)
        schedule.set(.init(weekday: 4, minutes: 420))
        #expect(schedule.groups.map(\.weekdays) == [[2, 6], [4]])
    }

    @Test func upcomingSkipsPastTimesAndATrainedToday() {
        let schedule = TrainingSchedule(weekdays: [2, 4], minutes: 17 * 60)
        #expect(schedule.upcoming(now: date(6), trainedToday: false, horizonDays: 7, calendar: calendar).map(\.date)
            == [date(17), date(day: 2, 17)])
        #expect(schedule.upcoming(now: date(6), trainedToday: true, horizonDays: 7, calendar: calendar).map(\.date)
            == [date(day: 2, 17)])
    }
}

struct NotificationPlanTests {
    @Test func nothingIsPlannedByDefault() {
        #expect(plan(ReminderState()).isEmpty)
    }

    @Test func trainingNamesTheDaysPlanThenUpNext() {
        let legs = UUID()
        var state = ReminderState()
        state.schedule = TrainingSchedule(slots: [.init(weekday: 2, minutes: 1020), .init(weekday: 3, minutes: 1020, planID: legs)])
        state.planNames = [legs: "Legs"]
        state.upNextPlan = "Push"
        let bodies = plan(state).map(\.body)
        #expect(bodies.prefix(3) == ["Up next: Push.", "Up next: Legs.", "Your workout is waiting."])
    }

    @Test func loggedMealsAreSkippedTodayOnly() {
        var state = ReminderState()
        state.mealRemindersOn = true
        state.loggedMealsToday = [.breakfast]
        let planned = plan(state)
        #expect(dates(planned, .breakfast).first == date(day: 1, 8, 30))
        #expect(dates(planned, .lunch).first == date(12, 30))
    }

    @Test func waterStopsForTodayOnceTheGoalIsReached() {
        var preferences = ReminderPreferences()
        preferences.waterOn = true
        var state = ReminderState()
        state.waterToday = 8
        #expect(dates(plan(preferences, state), .water).first == date(day: 1, 9))
    }

    @Test func nudgesStayOutOfQuietHoursAndUnderTheDailyLimit() {
        var preferences = ReminderPreferences()
        preferences.waterOn = true
        preferences.waterEveryHours = 1
        preferences.waterFromMinutes = 0
        preferences.waterUntilMinutes = 23 * 60
        preferences.nudgesPerDay = 2
        let water = dates(plan(preferences, ReminderState(), now: date(0, 30)), .water)
        #expect(Array(water.prefix(3)) == [date(7), date(8), date(day: 1, 7)])
    }

    @Test func quietHoursRunPastMidnight() {
        let preferences = ReminderPreferences()
        #expect(preferences.isQuiet(date(23), calendar: calendar))
        #expect(preferences.isQuiet(date(6, 59), calendar: calendar))
        #expect(!preferences.isQuiet(date(7), calendar: calendar))
    }

    @Test func proteinMentionsWhatIsLeft() {
        var preferences = ReminderPreferences()
        preferences.proteinOn = true
        var state = ReminderState()
        state.proteinGoal = 150
        state.proteinToday = 90
        #expect(plan(preferences, state).first?.body == "About 60 g left to reach today's goal.")
        state.proteinToday = 130
        #expect(plan(preferences, state).isEmpty)
    }

    @Test func streakIsMentionedOnTheLastDayOfAnEmptyWeek() {
        var preferences = ReminderPreferences()
        preferences.streakOn = true
        var state = ReminderState()
        state.weekStreak = 3
        #expect(dates(plan(preferences, state), .streak) == [date(day: 6, 12)])
        state.trainedThisWeek = true
        #expect(plan(preferences, state).isEmpty)
    }

    @Test func aWorkoutLeftOpenIsRemindedAfterFortyFiveMinutes() {
        var preferences = ReminderPreferences()
        preferences.unfinishedWorkoutOn = true
        var state = ReminderState()
        state.activeWorkoutLastActivity = date(6)
        #expect(dates(plan(preferences, state), .unfinishedWorkout) == [date(6, 45)])
        #expect(plan(preferences, state, now: date(8)).isEmpty)
    }

    @Test func sleepRemindersRepeatDailyAndWrapAroundMidnight() {
        var state = ReminderState()
        state.sleep.caffeineOn = true
        state.sleep.bedtimeMinutes = 60
        #expect(plan(state).map(\.trigger) == [.daily(minutes: 17 * 60)])
    }

    @Test func theBudgetKeepsRepeatingAndSoonestReminders() {
        var state = ReminderState()
        state.weeklyReportOn = true
        state.mealRemindersOn = true
        let planned = plan(state, budget: 3)
        #expect(planned.map(\.kind) == [.weeklyReport, .breakfast, .lunch])
        #expect(Set(plan(state).map(\.id)).count == plan(state).count)
    }

    @Test func olderPreferenceFilesStillDecode() throws {
        let decoded = try JSONDecoder().decode(ReminderPreferences.self, from: Data(#"{"waterOn":true}"#.utf8))
        #expect(decoded.waterOn)
        #expect(decoded.breakfastMinutes == 510)
        #expect(decoded.schedule == nil)
    }
}
