import Foundation
import Overlo4dCore
import UserNotifications

/// Turns `NotificationPlanner`'s result into pending notifications. It replaces everything it
/// scheduled before, so call `refresh` whenever a setting or the log may have changed.
/// Timers (rest, stopwatch, fast) and the peptide tracker schedule their own.
@MainActor
final class ReminderScheduler {
    static let shared = ReminderScheduler()

    /// Key in `userInfo` holding the overlo4d:// link a tap opens.
    static let linkKey = "link"
    static let waterCategory = "plan.water"
    static let snoozableCategory = "plan.snoozable"

    /// iOS keeps 64 pending notifications an app; the rest is left for timers and, in the xtool
    /// build, the peptide tracker's own reminders.
    #if APP_STORE
    private static let budget = 56
    #else
    private static let budget = 36
    #endif

    private static let scheduledKey = "reminders.scheduled"
    /// Identifiers used before the planner, cleared so nothing fires twice after updating.
    private static let legacyIDs = (0..<21).map { "train.day.\($0)" } + [
        "train.nudge", "train.report", "food.breakfast", "food.lunch", "food.dinner",
        "sleep.windDown", "sleep.bedtime", "sleep.morning", "sleep.caffeine",
    ]

    private weak var gym: GymStore?
    private weak var food: FoodStore?
    private weak var sleep: SleepStore?

    /// Call at launch and again when the stores are reloaded.
    func connect(gym: GymStore, food: FoodStore, sleep: SleepStore) {
        self.gym = gym
        self.food = food
        self.sleep = sleep
    }

    func refresh(now: Date = .now) {
        guard let gym, let food, let sleep else { return }
        let planned = NotificationPlanner.plan(
            ReminderSettings.preferences, state: state(gym: gym, food: food, sleep: sleep, now: now),
            now: now, budget: Self.budget
        )
        let center = UNUserNotificationCenter.current()
        let previous = UserDefaults.standard.stringArray(forKey: Self.scheduledKey) ?? []
        center.removePendingNotificationRequests(withIdentifiers: previous + Self.legacyIDs)
        planned.forEach { center.add(request(for: $0)) }
        UserDefaults.standard.set(planned.map(\.id), forKey: Self.scheduledKey)
    }

    private func state(gym: GymStore, food: FoodStore, sleep: SleepStore, now: Date) -> ReminderState {
        let defaults = UserDefaults.standard
        let calendar = Calendar.current
        var state = ReminderState()

        if defaults.bool(forKey: ReminderSettings.Keys.trainingOn) { state.schedule = ReminderSettings.schedule }
        state.breakNudgeDays = defaults.integer(forKey: ReminderSettings.Keys.breakNudgeDays)
        state.weeklyReportOn = defaults.bool(forKey: ReminderSettings.Keys.weeklyReport)
        // A walk or other light activity in Health doesn't count as training. The workout in
        // progress does, so "Time to train" doesn't fire in the middle of it.
        let trained = gym.workouts.map(\.startedAt) + gym.cardio.map(\.start)
            + gym.healthWorkouts.filter(\.isStrengthLike).map(\.start)
            + [gym.activeWorkout?.startedAt].compactMap { $0 }
        state.lastWorkout = trained.max()
        state.trainedToday = state.lastWorkout.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        state.trainedThisWeek = trained.contains { $0 >= gym.weekStart(now) }
        state.weekStreak = gym.weekStreak
        state.upNextPlan = gym.upNext(now: now)?.plan.name
        state.planNames = Dictionary(gym.plans.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        state.isDeloading = gym.isDeloading
        // Sets carry no time of their own; planning happens as the app is left, so now is close.
        state.activeWorkoutLastActivity = gym.activeWorkout == nil ? nil : now

        let recovering = gym.recovery(now: now).filter { $0.value.readyAt > now }
        state.recoveredAt = recovering.values.map(\.readyAt).max()
        // Longest wait first.
        state.recoveringMuscles = recovering.sorted { $0.value.readyAt > $1.value.readyAt }.map(\.key.label)

        let today = food.today
        let summary = food.summary(today)
        state.mealRemindersOn = food.remindsMeals
        state.loggedMealsToday = Set(Meal.allCases.filter { !food.entries(today, meal: $0).isEmpty })
        state.waterToday = food.water(today)
        state.waterGoal = food.waterGoal
        state.proteinToday = summary.eaten.protein
        state.proteinGoal = food.hasGoal ? summary.goal.protein : 0

        state.sleep.windDownAndBedtimeOn = sleep.remindersOn
        state.sleep.morningCheckInOn = sleep.morningCheckInOn
        state.sleep.caffeineOn = sleep.caffeineReminderOn
        state.sleep.bedtimeMinutes = sleep.bedtimeMinutes
        state.sleep.windDownStartMinutes = sleep.windDownStartMinutes
        state.sleep.wakeMinutes = sleep.wakeMinutes
        state.sleep.bedtimeText = SleepStore.clock(sleep.bedtimeMinutes)
        state.sleep.wakeText = SleepStore.clock(sleep.wakeMinutes)
        state.sleep.goalText = Fmt.sleep(sleep.goal)
        return state
    }

    /// Says which records and milestones a workout brought, when it was finished away from the phone.
    func announceAchievements(of workout: Workout, gym: GymStore) {
        guard ReminderSettings.preferences.achievementsOn else { return }
        let records = gym.recordCount(in: workout)
        var parts: [String] = []
        if records > 0 { parts.append(records == 1 ? "1 new record" : "\(records) new records") }
        parts += gym.milestonesReached(by: workout).map { "\($0.kind.title): \($0.kind.format($0.reached ?? $0.value))" }
        guard !parts.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(workout.name) saved"
        content.body = parts.joined(separator: " · ")
        content.sound = .default
        content.userInfo = AppLink.history.url.map { [Self.linkKey: $0.absoluteString] } ?? [:]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "achievement.\(workout.id)", content: content, trigger: nil))
    }

    private func request(for planned: PlannedNotification) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = planned.title
        content.body = planned.body
        // Wind down is meant to be gentle.
        content.sound = planned.kind == .windDown ? nil : .default
        content.userInfo = planned.link.url.map { [Self.linkKey: $0.absoluteString] } ?? [:]
        content.categoryIdentifier = switch planned.kind {
        case .water: Self.waterCategory
        case .training, .breakfast, .lunch, .dinner, .protein: Self.snoozableCategory
        default: ""
        }
        return UNNotificationRequest(identifier: planned.id, content: content, trigger: trigger(for: planned.trigger))
    }

    private func trigger(for trigger: PlannedNotification.Trigger) -> UNCalendarNotificationTrigger {
        switch trigger {
        case .once(let date):
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            return UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        case .daily(let minutes):
            let parts = DateComponents(hour: minutes / 60, minute: minutes % 60)
            return UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        case .weekly(let weekday, let minutes):
            let parts = DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: weekday)
            return UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        }
    }
}
