import Foundation

/// Clears what the AI coach, removed in 0.28, left on this phone: its API key, connector token and settings.
enum RetiredCoachData {
    private static let keychainAccounts = ["anthropic-api-key", "coach-cloud-token"]
    private static let settings = [
        "coach.goal", "coach.model",
        "coachCloud.server", "coachCloud.lastSync", "coachCloud.fingerprint", "coachCloud.handled",
    ]

    static func remove() {
        keychainAccounts.forEach(Keychain.delete)
        settings.forEach(UserDefaults.standard.removeObject(forKey:))
    }
}
