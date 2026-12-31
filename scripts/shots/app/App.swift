import Overlo4dCore
import Overlo4dKit
import SwiftUI
import UserNotifications

// Temporary: posts the app's real notifications and renders its real share images, for pictures.

/// What `NotificationDelegate` (compiled here unchanged) refers to.
enum ReminderScheduler {
    static let linkKey = "link"
    static let waterCategory = "plan.water"
    static let snoozableCategory = "plan.snoozable"
}

@MainActor
final class LinkInbox {
    static let shared = LinkInbox()
    var link: AppLink?
}

@main
struct ShotsApp: App {
    init() {
        Typo.registerFonts()
        NotificationDelegate.shared.install()
    }

    var body: some Scene {
        WindowGroup {
            Color.black.task { await run() }
        }
    }

    private func run() async {
        let environment = ProcessInfo.processInfo.environment
        guard let page = environment["SHOT_PAGE"] else { return }
        if page == "share" {
            ShareShots.write(to: URL(fileURLWithPath: environment["SHOTS_DIR"] ?? NSTemporaryDirectory()))
            return
        }
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        center.removeAllDeliveredNotifications()
        center.removeAllPendingNotificationRequests()
        // Scheduled last to first, so the first in the list ends up on top.
        for (index, item) in Samples.page(page).reversed().enumerated() {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.categoryIdentifier = item.category
            // One thread each, so the pictures show every one instead of a stack.
            content.threadIdentifier = "\(page).\(index)"
            try? await center.add(UNNotificationRequest(
                identifier: "plan.\(page).\(index)", content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3 + Double(index), repeats: false)
            ))
        }
    }
}

struct Sample {
    let title: String
    let body: String
    var category = ""
}

enum Samples {
    /// Every planner reminder, with the wording the real planner produces.
    static func planned() -> [ReminderKind: PlannedNotification] {
        let calendar = Calendar.current
        let now = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: .now)!
        let today = calendar.component(.weekday, from: now)
        var preferences = ReminderPreferences()
        preferences.waterOn = true
        preferences.proteinOn = true
        preferences.unfinishedWorkoutOn = true
        preferences.streakOn = true
        preferences.quietHoursOn = false
        preferences.nudgesPerDay = 20

        var state = ReminderState()
        state.schedule = TrainingSchedule(slots: [.init(weekday: today, minutes: 18 * 60)])
        state.weeklyReportOn = true
        state.upNextPlan = "Push day"
        state.weekStreak = 6
        state.mealRemindersOn = true
        state.waterGoal = 8
        state.proteinGoal = 140
        state.proteinToday = 80
        state.sleep.windDownAndBedtimeOn = true
        state.sleep.morningCheckInOn = true
        state.sleep.caffeineOn = true
        state.sleep.bedtimeText = SampleText.clock(23, 0)
        state.sleep.wakeText = SampleText.clock(7, 0)
        state.sleep.goalText = "8h"

        var found: [ReminderKind: PlannedNotification] = [:]
        func collect(_ state: ReminderState) {
            for item in NotificationPlanner.plan(preferences, state: state, now: now, budget: 500) where found[item.kind] == nil {
                found[item.kind] = item
            }
        }
        collect(state)
        var onBreak = state
        onBreak.schedule = TrainingSchedule(slots: [.init(weekday: today % 7 + 1, minutes: 18 * 60)])
        onBreak.breakNudgeDays = 3
        onBreak.lastWorkout = now.addingTimeInterval(-3 * 86400)
        collect(onBreak)
        var running = state
        running.activeWorkoutLastActivity = now
        collect(running)
        return found
    }

    static func page(_ page: String) -> [Sample] {
        let planned = planned()
        func plan(_ kind: ReminderKind) -> Sample {
            let category = switch kind {
            case .water: ReminderScheduler.waterCategory
            case .training, .breakfast, .lunch, .dinner, .protein: ReminderScheduler.snoozableCategory
            default: ""
            }
            guard let item = planned[kind] else { return Sample(title: "MISSING \(kind.rawValue)", body: "") }
            return Sample(title: item.title, body: item.body, category: category)
        }
        return switch page {
        case "training": [plan(.training), plan(.breakNudge), plan(.streak), plan(.unfinishedWorkout), plan(.weeklyReport)]
        case "food": [plan(.breakfast), plan(.lunch), plan(.water), plan(.protein),
                      Sample(title: "Fast complete", body: "\(FastingLog.label(hours: 16)) done. Break it with protein and vegetables.")]
        case "sleep": [plan(.windDown), plan(.bedtime), plan(.morningCheckIn), plan(.caffeine)]
        case "timers": [Sample(title: "Rest over", body: "Next set."), Sample(title: "Countdown done", body: "")]
        case "water-buttons": [plan(.water)]
        default: [plan(.training)]
        }
    }
}

enum SampleText {
    static func clock(_ hour: Int, _ minute: Int) -> String {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now)!
            .formatted(date: .omitted, time: .shortened)
    }
}
