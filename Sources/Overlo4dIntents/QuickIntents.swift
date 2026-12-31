import AppIntents
import Overlo4dKit

/// Actions for Siri, Shortcuts, widget buttons and Control Center. Store build only, like the Lock
/// Screen buttons. Each one is an overlo4d:// link handed to the app, which already knows what to do
/// with it; `LiveActivityIntent` makes the system run it in the app's process even from a widget.
@MainActor
enum QuickIntentHandler {
    /// Set by the app at launch; returns a sentence saying what was done.
    static var run: (@MainActor (String) async -> String)?

    static func perform(_ link: String) async -> String {
        await run?(link) ?? ""
    }
}

struct LogWaterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log a glass of water"

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let message = await QuickIntentHandler.perform("overlo4d://water?glasses=1")
        return .result(dialog: "\(message)")
    }
}

struct LogWeightIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log body weight"

    /// In the unit chosen in Settings, so Siri's question names it.
    @Parameter(title: "Weight") var weight: Double?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let unit = SharedUnit.label
        guard let weight else {
            throw $weight.needsValueError("What's your weight in \(unit == "lb" ? "pounds" : "kilograms")?")
        }
        // The link takes either unit and refuses a weight that can't be right.
        let message = await QuickIntentHandler.perform("overlo4d://weight?\(unit)=\(weight)")
        return .result(dialog: "\(message.isEmpty ? "That weight doesn't look right." : message)")
    }
}

struct StartRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start a rest timer"

    @Parameter(title: "Seconds", default: 90, inclusiveRange: (5, 1800)) var seconds: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let message = await QuickIntentHandler.perform("overlo4d://rest?seconds=\(seconds)")
        return .result(dialog: "\(message)")
    }
}

/// Opens the app on the running workout, or starts the plan that is up next.
struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a workout"
    static let supportedModes: IntentModes = .foreground

    @MainActor
    func perform() async throws -> some IntentResult {
        _ = await QuickIntentHandler.perform("overlo4d://start")
        return .result()
    }
}
