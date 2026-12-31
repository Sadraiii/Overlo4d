import Foundation
import Overlo4dCore
import UserNotifications

/// Where the reminder choices are saved. The training, sleep and meal switches keep the keys they
/// had before the planner; `preferences` holds everything added with it.
enum ReminderSettings {
    enum Keys {
        static let trainingOn = "reminders.enabled"
        static let trainingDays = "reminders.days"
        static let trainingMinutes = "reminders.minutes"
        static let breakNudgeDays = "reminders.nudgeDays"
        static let weeklyReport = "reminders.weeklyReport"
        /// `ReminderPreferences` as JSON text, so it fits in the backup's settings file.
        static let preferences = "reminders.preferences"
    }

    static let defaultTrainingMinutes = 17 * 60 + 30

    static var preferences: ReminderPreferences {
        get { decode(UserDefaults.standard.string(forKey: Keys.preferences) ?? "") }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: Keys.preferences)
        }
    }

    static func decode(_ text: String) -> ReminderPreferences {
        (try? JSONDecoder().decode(ReminderPreferences.self, from: Data(text.utf8))) ?? ReminderPreferences()
    }

    /// The training days in force: the per-day schedule once edited, otherwise the older
    /// "same time on these days" setting.
    static var schedule: TrainingSchedule {
        if let schedule = preferences.schedule { return schedule }
        let defaults = UserDefaults.standard
        return TrainingSchedule(
            weekdays: WorkoutReminders.decode(defaults.string(forKey: Keys.trainingDays) ?? ""),
            minutes: defaults.object(forKey: Keys.trainingMinutes) as? Int ?? defaultTrainingMinutes
        )
    }

    /// Call when the user switches a reminder on, never at launch.
    static func requestPermission() {
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
    }
}
