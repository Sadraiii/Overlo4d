import Foundation

/// Clears what removed features left on this phone: the AI coach's API key, connector token and settings
/// (0.28), and Workout API's key, settings and downloaded demos (0.30).
enum RetiredData {
    private static let keychainAccounts = ["anthropic-api-key", "coach-cloud-token", "workoutapi-api-key"]
    private static let settings = [
        "coach.goal", "coach.model",
        "coachCloud.server", "coachCloud.lastSync", "coachCloud.fingerprint", "coachCloud.handled",
        "exerciseDemo.style", "workoutapi.overrides", "workoutapi.thumbnails", "workoutapi.variant",
    ]
    /// The Workout API exercise list, drawings and downloaded photos.
    private static let demoFolder = URL.applicationSupportDirectory.appending(path: "ExerciseAnimations", directoryHint: .isDirectory)

    static func remove() {
        keychainAccounts.forEach(Keychain.delete)
        settings.forEach(UserDefaults.standard.removeObject(forKey:))
        // Absent on a new phone and after the first launch, which is fine.
        try? FileManager.default.removeItem(at: demoFolder)
    }
}
