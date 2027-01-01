#if APP_STORE
import Foundation
import Observation
import Overlo4dCore

/// The optional account: signing in, the encryption key and syncing. Everything works without it.
@MainActor
@Observable
final class CloudStore {
    enum Step: Equatable {
        case signedOut
        /// A code was emailed to finish creating the account.
        case confirmingEmail(String)
        /// A code was emailed to choose a new password.
        case resettingPassword(String)
        /// Signed in, but this phone doesn't have the key the account's data is locked with.
        case needsRecoveryCode
        /// A new key was just made; its code has to be written down.
        case showingRecoveryCode(String)
        case ready
    }

    private(set) var step = Step.signedOut
    private(set) var email: String?
    private(set) var isBusy = false
    private(set) var problem: String?
    private(set) var lastSync = UserDefaults.standard.object(forKey: Keys.lastSync) as? Date
    /// Set when a sync would remove a lot everywhere, until the user decides.
    private(set) var largeRemoval: Int?

    /// Wired up by the app: whether data may be replaced now, writing pending edits, reloading after.
    @ObservationIgnored var canSync: () -> Bool = { true }
    @ObservationIgnored var willSync: () -> Void = {}
    @ObservationIgnored var dataChanged: () -> Void = {}

    private enum Keys {
        static let lastSync = "cloud.lastSync"
    }

    @ObservationIgnored private let backup: BackupStore
    @ObservationIgnored private var client: CloudClient?
    @ObservationIgnored private var userID: String?

    init(backup: BackupStore, server: CloudServer? = CloudConfig.server) {
        self.backup = backup
        guard let server else { return }
        let session = CloudKeys.session().flatMap { try? JSONDecoder().decode(CloudSession.self, from: $0) }
        client = CloudClient(server: server, session: session, send: Self.send) { session in
            CloudKeys.saveSession(session.flatMap { try? JSONEncoder().encode($0) })
        }
        if let session {
            userID = session.userID
            email = session.email
            step = CloudKeys.syncKey(for: session.userID) == nil ? .needsRecoveryCode : .ready
        }
    }

    var isAvailable: Bool { client != nil }

    private static let send: CloudClient.Send = { request in
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        for (field, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: field) }
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            guard let response = response as? HTTPURLResponse else { throw CloudError.unexpectedReply }
            return (data, response.statusCode)
        } catch is URLError {
            throw CloudError.offline
        }
    }

    // MARK: Signing in

    func signUp(email: String, password: String) async {
        await attempt { client in
            try await client.signUp(email: email, password: password)
            self.step = .confirmingEmail(email)
        }
    }

    func confirm(email: String, code: String) async {
        await attempt { client in
            try await client.confirm(email: email, code: code)
            try await self.signedIn(client)
        }
    }

    func signIn(email: String, password: String) async {
        await attempt { client in
            try await client.signIn(email: email, password: password)
            try await self.signedIn(client)
        }
    }

    func signInWithApple(identityToken: String, nonce: String) async {
        await attempt { client in
            try await client.signInWithApple(identityToken: identityToken, nonce: nonce)
            try await self.signedIn(client)
        }
    }

    func requestPasswordReset(email: String) async {
        await attempt { client in
            try await client.requestPasswordReset(email: email)
            self.step = .resettingPassword(email)
        }
    }

    func resetPassword(email: String, code: String, newPassword: String) async {
        await attempt { client in
            try await client.resetPassword(email: email, code: code, newPassword: newPassword)
            try await self.signedIn(client)
        }
    }

    func startOver() {
        step = .signedOut
        problem = nil
    }

    private func signedIn(_ client: CloudClient) async throws {
        guard let session = await client.session else { throw CloudError.signedOut }
        userID = session.userID
        email = session.email
        if CloudKeys.syncKey(for: session.userID) != nil {
            step = .ready
        } else if try await client.pull(after: 0).isEmpty {
            let key = SealedSyncCipher.newKey()
            try keep(key, for: session.userID)
            step = .showingRecoveryCode(RecoveryCode.string(for: key))
        } else {
            step = .needsRecoveryCode
        }
    }

    // MARK: Key

    private struct Problem: Error {
        let message: String
    }

    private func keep(_ key: Data, for userID: String) throws {
        guard CloudKeys.saveSyncKey(key, for: userID) else {
            throw Problem(message: "Couldn't save the key in the Keychain. Unlock your iPhone and try again.")
        }
    }

    func useRecoveryCode(_ code: String) async {
        await attempt { client in
            guard let userID = self.userID, let key = RecoveryCode.key(from: code),
                  let cipher = SealedSyncCipher(key: key) else {
                throw Problem(message: "That code isn't complete. Check it and try again.")
            }
            if let record = try await client.pull(after: 0).first, (try? cipher.open(record.data, id: record.id)) == nil {
                throw Problem(message: "That code doesn't open this account's data.")
            }
            try self.keep(key, for: userID)
            self.step = .ready
        }
    }

    func recoveryCodeSaved() {
        step = .ready
    }

    var recoveryCode: String? {
        userID.flatMap(CloudKeys.syncKey).map(RecoveryCode.string)
    }

    // MARK: Syncing

    func sync(allowingLargeRemoval: Bool = false) async {
        guard step == .ready, let userID, canSync(),
              let cipher = CloudKeys.syncKey(for: userID).flatMap(SealedSyncCipher.init) else { return }
        await attempt { client in
            self.largeRemoval = nil
            self.willSync()
            let before = try self.backup.snapshot()
            let journal = try self.readJournal(userID)
            // A copy of this phone as it was before it ever synced.
            if journal.isEmpty { try before.encoded().write(to: Self.beforeSyncURL, options: .atomic) }
            let result = try await SyncEngine(transport: client, cipher: cipher).sync(
                files: before.files, changedAt: self.backup.modificationDates(), journal: journal,
                allowMassDeletion: allowingLargeRemoval
            )
            // Nothing may be typed over: if the data moved on while syncing, take it next time.
            let isUntouched = try self.backup.snapshot().fingerprint == before.fingerprint && self.canSync()
            if !result.files.isEmpty && !isUntouched {
                try self.writeJournal(result.journalWithoutReceived(previous: journal), userID)
                return
            }
            self.keepReplaced(result.replaced)
            try self.backup.applySynced(result.files)
            try self.writeJournal(result.journal, userID)
            self.lastSync = .now
            UserDefaults.standard.set(self.lastSync, forKey: Keys.lastSync)
            if !result.files.isEmpty { self.dataChanged() }
            if result.held > 0 {
                self.problem = "Some items need a newer version of Overlo4d. Update the app to see them."
            }
        }
    }

    // MARK: Leaving

    func signOut() async {
        await attempt { client in
            await client.signOut()
            self.forgetAccount()
        }
    }

    func deleteAccount() async {
        await attempt { client in
            try await client.deleteAccount()
            if let userID = self.userID {
                CloudKeys.deleteSyncKey(for: userID)
                try? FileManager.default.removeItem(at: Self.journalURL(userID))
            }
            self.forgetAccount()
        }
    }

    private func forgetAccount() {
        userID = nil
        email = nil
        lastSync = nil
        UserDefaults.standard.removeObject(forKey: Keys.lastSync)
        step = .signedOut
    }

    // MARK: Files

    private static let beforeSyncURL = URL.documentsDirectory.appending(path: "before-sync.json")
    private static let replacedURL = URL.documentsDirectory.appending(path: "sync-replaced.json")

    private static func journalURL(_ userID: String) -> URL {
        URL.documentsDirectory.appending(path: "sync-journal-\(userID).json")
    }

    private func readJournal(_ userID: String) throws -> SyncJournal {
        let url = Self.journalURL(userID)
        guard FileManager.default.fileExists(atPath: url.path) else { return SyncJournal() }
        return try JSONDecoder().decode(SyncJournal.self, from: Data(contentsOf: url))
    }

    private func writeJournal(_ journal: SyncJournal, _ userID: String) throws {
        try JSONEncoder().encode(journal).write(to: Self.journalURL(userID), options: .atomic)
    }

    /// Keeps this phone's versions that lost to newer edits, so nothing typed is gone without trace.
    private func keepReplaced(_ replaced: [String: Data]) {
        guard !replaced.isEmpty else { return }
        var kept = (try? JSONDecoder().decode([String: Data].self, from: Data(contentsOf: Self.replacedURL))) ?? [:]
        kept.merge(replaced) { _, new in new }
        DataWriter.write(kept, to: Self.replacedURL)
    }

    // MARK: Errors

    private func attempt(_ work: (CloudClient) async throws -> Void) async {
        guard let client, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        problem = nil
        do {
            try await work(client)
        } catch CloudError.signedOut {
            forgetAccount()
            problem = "You were signed out. Sign in again."
        } catch SyncError.massDeletion(_, let count) {
            largeRemoval = count
        } catch {
            problem = Self.message(for: error)
        }
    }

    private static func message(for error: Error) -> String {
        switch error {
        case let error as Problem: error.message
        case CloudError.offline: "You're offline. Your data is safe on this iPhone."
        case CloudError.refused(let explanation): explanation
        case SyncError.updateRequired: "Update Overlo4d on this iPhone to keep syncing."
        case SyncError.wrongKey: "The key on this iPhone doesn't open the account's data."
        case SyncError.unreadable, SyncError.missing:
            "Some data on this iPhone couldn't be read, so nothing was synced. Restore a backup or try again."
        default: "Something went wrong. Nothing on this iPhone was changed; try again."
        }
    }
}
#endif
