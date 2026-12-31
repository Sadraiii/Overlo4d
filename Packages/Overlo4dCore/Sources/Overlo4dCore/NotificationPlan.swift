import Foundation

/// Every reminder the planner can schedule.
public enum ReminderKind: String, Sendable, CaseIterable {
    case training, breakNudge, weeklyReport, unfinishedWorkout, streak, recovery
    case breakfast, lunch, dinner, water, protein
    case windDown, bedtime, morningCheckIn, caffeine

    /// Reminders the app decides to send, rather than ones set for a time the user chose.
    /// These respect quiet hours and the daily limit.
    public var isNudge: Bool {
        switch self {
        case .breakNudge, .streak, .recovery, .water, .protein: true
        default: false
        }
    }

    public var meal: Meal? {
        switch self {
        case .breakfast: .breakfast
        case .lunch: .lunch
        case .dinner: .dinner
        default: nil
        }
    }
}

/// Reminder choices added in 0.35. The older switches (training days, sleep, meals) stay where they
/// were saved, so nothing is lost. Everything new starts off.
public struct ReminderPreferences: Codable, Sendable, Equatable {
    public var breakfastMinutes = 8 * 60 + 30
    public var lunchMinutes = 12 * 60 + 30
    public var dinnerMinutes = 19 * 60

    public var waterOn = false
    public var waterEveryHours = 2
    public var waterFromMinutes = 9 * 60
    public var waterUntilMinutes = 21 * 60

    public var proteinOn = false
    public var proteinMinutes = 18 * 60

    public var unfinishedWorkoutOn = false
    public var streakOn = false
    public var streakMinutes = 12 * 60

    /// Says when the muscles trained last are ready again.
    public var recoveryOn = false
    /// Announces new records and milestones from a workout finished on the Watch.
    public var achievementsOn = false

    public var quietHoursOn = true
    public var quietFromMinutes = 22 * 60
    public var quietUntilMinutes = 7 * 60
    public var nudgesPerDay = 3

    /// Per-day training times and plans; nil until the user edits them, which keeps the older
    /// "same time on these days" setting in charge.
    public var schedule: TrainingSchedule?

    public init() {}

    public init(from decoder: Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, into value: inout T) throws {
            value = try values.decodeIfPresent(T.self, forKey: key) ?? value
        }
        try read(.breakfastMinutes, into: &breakfastMinutes)
        try read(.lunchMinutes, into: &lunchMinutes)
        try read(.dinnerMinutes, into: &dinnerMinutes)
        try read(.waterOn, into: &waterOn)
        try read(.waterEveryHours, into: &waterEveryHours)
        try read(.waterFromMinutes, into: &waterFromMinutes)
        try read(.waterUntilMinutes, into: &waterUntilMinutes)
        try read(.proteinOn, into: &proteinOn)
        try read(.proteinMinutes, into: &proteinMinutes)
        try read(.unfinishedWorkoutOn, into: &unfinishedWorkoutOn)
        try read(.streakOn, into: &streakOn)
        try read(.streakMinutes, into: &streakMinutes)
        try read(.recoveryOn, into: &recoveryOn)
        try read(.achievementsOn, into: &achievementsOn)
        try read(.quietHoursOn, into: &quietHoursOn)
        try read(.quietFromMinutes, into: &quietFromMinutes)
        try read(.quietUntilMinutes, into: &quietUntilMinutes)
        try read(.nudgesPerDay, into: &nudgesPerDay)
        schedule = try values.decodeIfPresent(TrainingSchedule.self, forKey: .schedule)
    }

    /// True when `date` falls in quiet hours, which may run past midnight.
    public func isQuiet(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard quietHoursOn, quietFromMinutes != quietUntilMinutes else { return false }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return quietFromMinutes < quietUntilMinutes
            ? (quietFromMinutes..<quietUntilMinutes).contains(minutes)
            : minutes >= quietFromMinutes || minutes < quietUntilMinutes
    }
}

/// Everything the planner needs to know about the app at the moment of planning.
public struct ReminderState: Sendable, Equatable {
    public struct Sleep: Sendable, Equatable {
        public var windDownAndBedtimeOn = false
        public var morningCheckInOn = false
        public var caffeineOn = false
        public var bedtimeMinutes = 23 * 60
        public var windDownStartMinutes = 22 * 60 + 15
        public var wakeMinutes = 7 * 60
        /// Already formatted for the user's locale, e.g. "22:45" and "8 h 00".
        public var bedtimeText = ""
        public var wakeText = ""
        public var goalText = ""

        public init() {}
    }

    public var schedule = TrainingSchedule()
    /// Remind after this many days without a workout; 0 = off.
    public var breakNudgeDays = 0
    public var weeklyReportOn = false
    public var lastWorkout: Date?
    public var trainedToday = false
    /// Weeks in a row with a workout, and whether this week already has one.
    public var weekStreak = 0
    public var trainedThisWeek = false
    public var upNextPlan: String?
    /// When the last muscle still recovering is ready, and the muscles that were recovering.
    public var recoveredAt: Date?
    public var recoveringMuscles: [String] = []
    public var planNames: [UUID: String] = [:]
    public var isDeloading = false
    /// When the workout in progress last changed (a set ticked, or its start); nil when none runs.
    public var activeWorkoutLastActivity: Date?

    public var mealRemindersOn = false
    public var loggedMealsToday: Set<Meal> = []
    public var waterToday = 0
    public var waterGoal = 8
    public var proteinToday = 0.0
    /// Grams; 0 when no nutrition goal is set.
    public var proteinGoal = 0.0

    public var sleep = Sleep()

    public init() {}
}

public struct PlannedNotification: Sendable, Equatable, Identifiable {
    public enum Trigger: Sendable, Equatable {
        case once(Date)
        /// Every day at this many minutes after midnight.
        case daily(minutes: Int)
        /// Every week on this calendar weekday.
        case weekly(weekday: Int, minutes: Int)
    }

    public let id: String
    public let kind: ReminderKind
    public let trigger: Trigger
    public let title: String
    public let body: String
    /// Where a tap on it goes.
    public let link: AppLink
}

/// Works out which notifications should be pending, from the settings and the log. Pure, so the
/// rules can be tested; the app replaces what is pending with the result whenever either changes.
/// Conditions such as "not logged yet" are checked at planning time, so logging something plans again.
public enum NotificationPlanner {
    /// Every identifier the planner creates starts with this.
    public static let idPrefix = "plan."

    /// How far ahead each dated reminder is scheduled. Short where the text depends on today, so a
    /// phone left alone goes quiet instead of nagging.
    private static let trainingDays = 21
    private static let mealDays = 5
    private static let conditionalDays = 3
    /// How long after the last ticked set a workout counts as left open.
    static let unfinishedAfter: TimeInterval = 45 * 60
    /// Protein below this share of the goal by the evening is worth a mention.
    private static let proteinShortfall = 0.8

    /// - Parameter budget: the most pending notifications to use; iOS keeps only 64 for an app.
    public static func plan(_ preferences: ReminderPreferences, state: ReminderState, now: Date,
                            budget: Int, calendar: Calendar = .current) -> [PlannedNotification] {
        let context = Context(preferences: preferences, state: state, now: now, calendar: calendar)
        let repeating = sleep(context) + weeklyReport(context)
        let dated = training(context) + unfinished(context) + meals(context)
            + limited(breakNudge(context) + streak(context) + recovery(context) + protein(context) + water(context), context)
        let soonest = dated.sorted { ($0.date, $0.item.id) < ($1.date, $1.item.id) }.map(\.item)
        return Array((repeating + soonest).prefix(max(budget, 0)))
    }

    private struct Context {
        let preferences: ReminderPreferences
        let state: ReminderState
        let now: Date
        let calendar: Calendar

        /// `minutes` after midnight, `offset` days from today, when that is still ahead.
        func future(dayOffset offset: Int, minutes: Int) -> Date? {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let date = WorkoutReminders.time(on: day, minutes: minutes, calendar: calendar),
                  date > now
            else { return nil }
            return date
        }
    }

    private typealias Dated = (date: Date, item: PlannedNotification)

    private static func dated(_ kind: ReminderKind, _ date: Date, suffix: String, title: String, body: String, link: AppLink) -> Dated {
        (date, PlannedNotification(id: "\(idPrefix)\(kind.rawValue).\(suffix)", kind: kind, trigger: .once(date),
                                   title: title, body: body, link: link))
    }

    /// Applies quiet hours and the daily limit to the app's own nudges. Earlier in this list wins.
    private static func limited(_ nudges: [Dated], _ context: Context) -> [Dated] {
        var perDay: [Date: Int] = [:]
        return nudges.filter { nudge in
            guard !context.preferences.isQuiet(nudge.date, calendar: context.calendar) else { return false }
            let day = context.calendar.startOfDay(for: nudge.date)
            guard perDay[day, default: 0] < context.preferences.nudgesPerDay else { return false }
            perDay[day, default: 0] += 1
            return true
        }
    }

    // MARK: Training

    private static func training(_ context: Context) -> [Dated] {
        let state = context.state
        let sessions = state.schedule.upcoming(now: context.now, trainedToday: state.trainedToday,
                                               horizonDays: trainingDays, calendar: context.calendar)
        return sessions.enumerated().map { index, session in
            // Without a plan of its own, only the next reminder can name "Up next"; later ones would be stale.
            let plan = session.slot.planID.flatMap { state.planNames[$0] } ?? (index == 0 ? state.upNextPlan : nil)
            var body = plan.map { "Up next: \($0)." } ?? "Your workout is waiting."
            if index == 0, state.isDeloading { body += " Deload week, so keep it light." }
            return dated(.training, session.date, suffix: "\(index)", title: "Time to train", body: body,
                         link: .train)
        }
    }

    private static func breakNudge(_ context: Context) -> [Dated] {
        let state = context.state
        guard state.activeWorkoutLastActivity == nil else { return [] }
        let minutes = state.schedule.slots.first?.minutes ?? 17 * 60 + 30
        let settings = WorkoutReminders.Settings(days: [], minutes: minutes, nudgeAfterDays: state.breakNudgeDays)
        guard let date = WorkoutReminders.nudge(settings, lastWorkout: state.lastWorkout, now: context.now, calendar: context.calendar),
              // A training day already has its reminder.
              state.schedule.slot(on: date, calendar: context.calendar) == nil
        else { return [] }
        let body = state.upNextPlan.map { "It's been a few days. \($0) is ready when you are." }
            ?? "It's been a few days since your last workout. Even a short session keeps the habit."
        return [dated(.breakNudge, date, suffix: "0", title: "Ready for the next one?", body: body, link: .train)]
    }

    /// Once, on the last day of a week that would break the streak.
    private static func streak(_ context: Context) -> [Dated] {
        let state = context.state
        guard context.preferences.streakOn, state.weekStreak > 0, !state.trainedThisWeek,
              state.activeWorkoutLastActivity == nil,
              let week = context.calendar.dateInterval(of: .weekOfYear, for: context.now),
              let lastDay = context.calendar.date(byAdding: .day, value: -1, to: week.end),
              let date = WorkoutReminders.time(on: lastDay, minutes: context.preferences.streakMinutes, calendar: context.calendar),
              date > context.now
        else { return [] }
        let weeks = state.weekStreak == 1 ? "1 week" : "\(state.weekStreak) weeks"
        return [dated(.streak, date, suffix: "0", title: "Keep your streak",
                      body: "Train today to make it more than \(weeks) in a row.", link: .train)]
    }

    /// Once, when everything trained has recovered. Training days already have their reminder.
    private static func recovery(_ context: Context) -> [Dated] {
        let state = context.state
        guard context.preferences.recoveryOn, state.activeWorkoutLastActivity == nil,
              let date = state.recoveredAt, date > context.now, !state.recoveringMuscles.isEmpty,
              state.schedule.slot(on: date, calendar: context.calendar) == nil
        else { return [] }
        let muscles = state.recoveringMuscles.prefix(3).joined(separator: ", ")
        return [dated(.recovery, date, suffix: "0", title: "Recovered",
                      body: "By the app's estimate, \(muscles) can be trained again.", link: .recovery)]
    }

    private static func unfinished(_ context: Context) -> [Dated] {
        guard context.preferences.unfinishedWorkoutOn, let last = context.state.activeWorkoutLastActivity else { return [] }
        let date = last.addingTimeInterval(unfinishedAfter)
        guard date > context.now else { return [] }
        return [dated(.unfinishedWorkout, date, suffix: "0", title: "Workout still running",
                      body: "Finish it to save your sets, or carry on.", link: .activeWorkout)]
    }

    private static func weeklyReport(_ context: Context) -> [PlannedNotification] {
        guard context.state.weeklyReportOn else { return [] }
        return [PlannedNotification(
            id: "\(idPrefix)\(ReminderKind.weeklyReport.rawValue)", kind: .weeklyReport,
            trigger: .weekly(weekday: context.calendar.firstWeekday, minutes: 8 * 60),
            title: "Your weekly report is ready", body: "See how last week went and what to do this week.",
            link: .report
        )]
    }

    // MARK: Food

    private static func meals(_ context: Context) -> [Dated] {
        guard context.state.mealRemindersOn else { return [] }
        let times: [(ReminderKind, Int)] = [
            (.breakfast, context.preferences.breakfastMinutes),
            (.lunch, context.preferences.lunchMinutes),
            (.dinner, context.preferences.dinnerMinutes),
        ]
        return (0..<mealDays).flatMap { offset in
            times.compactMap { kind, minutes -> Dated? in
                guard let meal = kind.meal,
                      !(offset == 0 && context.state.loggedMealsToday.contains(meal)),
                      let date = context.future(dayOffset: offset, minutes: minutes)
                else { return nil }
                return dated(kind, date, suffix: "\(offset)", title: meal.label,
                             body: "Log what you ate while you remember.", link: .food)
            }
        }
    }

    private static func water(_ context: Context) -> [Dated] {
        let preferences = context.preferences
        let step = max(preferences.waterEveryHours, 1) * 60
        guard preferences.waterOn, preferences.waterFromMinutes <= preferences.waterUntilMinutes else { return [] }
        let times = stride(from: preferences.waterFromMinutes, through: preferences.waterUntilMinutes, by: step)
        return (0..<conditionalDays).flatMap { offset -> [Dated] in
            if offset == 0, context.state.waterToday >= context.state.waterGoal { return [] }
            return times.compactMap { minutes in
                context.future(dayOffset: offset, minutes: minutes).map { date in
                    dated(.water, date, suffix: "\(offset).\(minutes)", title: "Time for water",
                          body: "A glass now keeps you on track for \(context.state.waterGoal).", link: .food)
                }
            }
        }
    }

    /// Today only: tomorrow's shortfall isn't known yet.
    private static func protein(_ context: Context) -> [Dated] {
        let state = context.state
        guard context.preferences.proteinOn, state.proteinGoal > 0,
              state.proteinToday < state.proteinGoal * proteinShortfall,
              let date = context.future(dayOffset: 0, minutes: context.preferences.proteinMinutes)
        else { return [] }
        let left = Int((state.proteinGoal - state.proteinToday).rounded())
        return [dated(.protein, date, suffix: "0", title: "Protein check",
                      body: "About \(left) g left to reach today's goal.", link: .food)]
    }

    // MARK: Sleep

    private static func sleep(_ context: Context) -> [PlannedNotification] {
        let sleep = context.state.sleep
        func daily(_ kind: ReminderKind, minutes: Int, title: String, body: String) -> PlannedNotification {
            let wrapped = ((minutes % 1440) + 1440) % 1440
            return PlannedNotification(id: "\(idPrefix)\(kind.rawValue)", kind: kind, trigger: .daily(minutes: wrapped),
                                       title: title, body: body, link: .sleep)
        }
        var planned: [PlannedNotification] = []
        if sleep.windDownAndBedtimeOn {
            planned.append(daily(.windDown, minutes: sleep.windDownStartMinutes, title: "Time to wind down",
                                 body: "Bed at \(sleep.bedtimeText). Lights down, phone away."))
            planned.append(daily(.bedtime, minutes: sleep.bedtimeMinutes, title: "Bedtime",
                                 body: "In bed now for \(sleep.goalText) before your \(sleep.wakeText) alarm."))
        }
        if sleep.morningCheckInOn {
            planned.append(daily(.morningCheckIn, minutes: sleep.wakeMinutes + 30, title: "How did you sleep?",
                                 body: "Rate last night and tag what happened. It shows what helps you sleep."))
        }
        if sleep.caffeineOn {
            planned.append(daily(.caffeine, minutes: sleep.bedtimeMinutes - 8 * 60, title: "Last call for caffeine",
                                 body: "Coffee after now can still keep you up at your \(sleep.bedtimeText) bedtime."))
        }
        return planned
    }
}
