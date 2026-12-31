#if APP_STORE
import AppIntents
import SwiftUI
import WidgetKit

/// Buttons for Control Center, the Lock Screen and the Action button.
struct Overlo4dControls: WidgetBundle {
    var body: some Widget {
        StartWorkoutControl()
        LogWaterControl()
    }
}

struct StartWorkoutControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "Overlo4dStartWorkout") {
            ControlWidgetButton(action: StartWorkoutIntent()) {
                Label("Start workout", systemImage: "play.fill")
            }
        }
        .displayName("Start workout")
    }
}

struct LogWaterControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "Overlo4dLogWater") {
            ControlWidgetButton(action: LogWaterIntent()) {
                Label("Log water", systemImage: "drop.fill")
            }
        }
        .displayName("Log a glass of water")
    }
}
#endif
