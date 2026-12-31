#if APP_STORE
import AppIntents

/// The phrases Siri knows without any setup.
struct Overlo4dShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartWorkoutIntent(), phrases: ["Start a workout in \(.applicationName)"],
                    shortTitle: "Start workout", systemImageName: "play.fill")
        AppShortcut(intent: LogWaterIntent(), phrases: ["Log water in \(.applicationName)"],
                    shortTitle: "Log water", systemImageName: "drop.fill")
        AppShortcut(intent: StartRestIntent(), phrases: ["Start a rest in \(.applicationName)"],
                    shortTitle: "Rest timer", systemImageName: "timer")
        AppShortcut(intent: LogWeightIntent(), phrases: ["Log my weight in \(.applicationName)"],
                    shortTitle: "Log weight", systemImageName: "scalemass.fill")
    }
}
#endif
