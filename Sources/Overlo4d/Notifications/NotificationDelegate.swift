import Foundation
import Overlo4dCore
import UserNotifications

/// Handles taps and buttons on the planner's notifications.
@MainActor
final class NotificationDelegate: NSObject, @preconcurrency UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    private static let logWaterAction = "log-water"
    private static let snoozeAction = "snooze"
    private static let snoozeSeconds: TimeInterval = 60 * 60

    /// Set by the app at launch: logs a glass of water, with or without a screen open.
    var logWater: (() -> Void)?

    /// Must run before launch finishes, so a tap that started the app is delivered.
    func install() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let logWater = UNNotificationAction(identifier: Self.logWaterAction, title: "Log a glass")
        let snooze = UNNotificationAction(identifier: Self.snoozeAction, title: "Remind me in 1 hour")
        center.setNotificationCategories([
            UNNotificationCategory(identifier: ReminderScheduler.waterCategory, actions: [logWater, snooze], intentIdentifiers: []),
            UNNotificationCategory(identifier: ReminderScheduler.snoozableCategory, actions: [snooze], intentIdentifiers: []),
        ])
    }

    /// Reminders also show while the app is open. Timers don't: the app reports those itself.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.identifier.hasPrefix(NotificationPlanner.idPrefix) ? [.banner, .sound, .list] : []
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let request = response.notification.request
        switch response.actionIdentifier {
        case Self.logWaterAction:
            logWater?()
        case Self.snoozeAction:
            // Its own prefix, so planning again doesn't cancel it.
            let again = UNNotificationRequest(
                identifier: "snooze.\(request.identifier)", content: request.content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: Self.snoozeSeconds, repeats: false)
            )
            try? await center.add(again)
        case UNNotificationDefaultActionIdentifier:
            guard let text = request.content.userInfo[ReminderScheduler.linkKey] as? String,
                  let url = URL(string: text), let link = AppLink.parse(url)
            else { return }
            LinkInbox.shared.link = link
        default:
            break
        }
    }
}
