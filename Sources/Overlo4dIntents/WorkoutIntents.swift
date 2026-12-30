import AppIntents

/// The buttons on the workout's Lock Screen banner and Dynamic Island. Store build only, compiled into
/// both the app and the widget: the widget draws the buttons, and the system runs them in the app.
enum WorkoutControl: Sendable {
    case tickSet
    case adjustRest(seconds: Int)
    case skipRest
}

@MainActor
enum WorkoutControls {
    /// Set by the app at launch; it stays nil in the widget, which never runs an intent.
    static var handler: (@MainActor (WorkoutControl) async -> Void)?
}

struct TickSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Tick off the next set"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await WorkoutControls.handler?(.tickSet)
        return .result()
    }
}

struct AdjustRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Change the rest"
    static let isDiscoverable = false

    @Parameter(title: "Seconds") var seconds: Int

    init() {}

    init(seconds: Int) {
        self.seconds = seconds
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await WorkoutControls.handler?(.adjustRest(seconds: seconds))
        return .result()
    }
}

struct SkipRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Skip the rest"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await WorkoutControls.handler?(.skipRest)
        return .result()
    }
}
