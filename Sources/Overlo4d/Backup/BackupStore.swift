import Foundation
import Observation
import Overlo4dCore
import Overlo4dKit
import UIKit

/// Backs up every data file to a folder the user picks, usually in iCloud Drive, and restores from it.
/// A folder bookmark works with any Apple ID, unlike an iCloud container, which needs a paid developer account.
@MainActor
@Observable
final class BackupStore {
    /// A backup found in the folder.
    struct Entry: Identifiable, Hashable {
        var id: String { name }
        let name: String
        let date: Date
        /// Still only in iCloud, not downloaded to this phone yet. Restoring downloads it.
        let inCloud: Bool
    }

    /// Where backups go, nil until a folder is chosen.
    private(set) var folderName: String?
    private(set) var lastBackup: Date?
    private(set) var backups: [Entry] = []
    /// The last thing that went wrong, shown under the backup controls.
    private(set) var problem: String?

    var autoBackup: Bool = UserDefaults.standard.object(forKey: Keys.auto) as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoBackup, forKey: Keys.auto) }
    }

    /// Also copy progress photos into the folder. Off unless chosen: they otherwise never leave the phone.
    var includesPhotos: Bool = UserDefaults.standard.bool(forKey: Keys.photos) {
        didSet {
            UserDefaults.standard.set(includesPhotos, forKey: Keys.photos)
            if includesPhotos && !oldValue && !isRestoring { backUpNow() }
        }
    }
    /// How copying the progress photos went, shown under the backup controls.
    private(set) var photoNote: String?
    @ObservationIgnored private var photoWork: Task<Void, Never>?
    @ObservationIgnored private var isRestoring = false

    private enum Keys {
        static let bookmark = "backup.folderBookmark"
        static let auto = "backup.auto"
        static let photos = "backup.photos"
        static let last = "backup.last"
        static let fingerprint = "backup.fingerprint"
    }

    /// Data files kept in Documents.
    private static let documentFiles = ["gym.json", "food.json", "sleep.json", "programs.json", "body.json"]
    /// Data files kept in the App Group, shared with the widgets.
    private static let sharedFiles = [SharedStorage.repsFile]
    private static let settingsFile = "settings.json"

    /// Settings that belong to the user rather than this phone. Health access and API keys are set up again on a new phone.
    private static let settingsKeys = [
        "defaultRestSeconds", "rest.autoStart", "rest.sound", "liveActivity.enabled", "recap.dismissedWeek", "changelog.seenVersion",
        "training.weeklyGoal", "workout.keepAwake", "progression.enabled", "progression.step", "home.layout",
        "reminders.enabled", "reminders.days", "reminders.minutes", "reminders.nudgeDays", "reminders.weeklyReport", "reminders.preferences", "deload.start", "deload.end", "deload.planned",
        "sleep.goalHours", "sleep.wakeMinutes", "sleep.reminders", "sleep.windDownMinutes", "sleep.morningCheckIn", "sleep.caffeineCutoff",
        "clock.mode", "clock.work", "clock.rest", "clock.rounds", "clock.countdown", "clock.minutes",
        "exerciseDemo.body", "deload.snoozedUntil", "dashboard.layout", "dashboard.span",
        "healthSavesWorkouts", Keys.photos,
    ]
    private static let sharedSettingsKeys = [Accent.storageKey, AppearanceMode.storageKey, SharedUnit.storageKey]

    private static var knownFiles: Set<String> { Set(documentFiles + sharedFiles + [settingsFile]) }

    private static func location(of file: String) -> URL {
        sharedFiles.contains(file) ? SharedStorage.url(for: file) : URL.documentsDirectory.appending(path: file)
    }

    init() {
        lastBackup = UserDefaults.standard.object(forKey: Keys.last) as? Date
        if let folder = resolveFolder() {
            folderName = folder.lastPathComponent
            refreshList()
        }
    }

    var isSetUp: Bool { folderName != nil }

    // MARK: Folder

    func chooseFolder(_ url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: Keys.bookmark)
            folderName = url.lastPathComponent
            problem = nil
        } catch {
            problem = "Couldn't use that folder. Pick a folder in iCloud Drive or On My iPhone."
            return
        }
        refreshList()
        if backups.isEmpty {
            backUpNow()
        } else {
            // A new phone picking the old phone's folder: don't add a backup of the still-empty app on the way out.
            if let current = try? snapshot() { UserDefaults.standard.set(current.fingerprint, forKey: Keys.fingerprint) }
        }
    }

    func forgetFolder() {
        UserDefaults.standard.removeObject(forKey: Keys.bookmark)
        UserDefaults.standard.removeObject(forKey: Keys.fingerprint)
        folderName = nil
        backups = []
        problem = nil
    }

    private func resolveFolder() -> URL? {
        guard let bookmark = UserDefaults.standard.data(forKey: Keys.bookmark) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale, let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(fresh, forKey: Keys.bookmark)
        }
        return url
    }

    /// Runs `body` with access to the backup folder.
    private func withFolder<T>(_ body: (URL) throws -> T) throws -> T {
        guard let folder = resolveFolder() else { throw Failure("Choose a backup folder first.") }
        let accessing = folder.startAccessingSecurityScopedResource()
        defer { if accessing { folder.stopAccessingSecurityScopedResource() } }
        return try body(folder)
    }

    func refreshList() {
        do {
            backups = try withFolder { folder in
                let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
                return names.compactMap { name in
                    BackupName.date(of: name).map {
                        Entry(name: BackupName.logicalName(name), date: $0, inCloud: name != BackupName.logicalName(name))
                    }
                }
                .sorted { $0.date > $1.date }
            }
        } catch {
            backups = []
            problem = "Couldn't open the backup folder. Choose it again."
        }
    }

    // MARK: Backing up

    /// Collects the data files and settings as they are on disk now. The stores save on every change.
    /// Throws when a file exists but can't be read (for example while the phone is locked), so a backup
    /// never leaves a file out: restoring one that did would delete that data.
    func snapshot() throws -> Backup {
        var files: [String: Data] = [:]
        for file in Self.documentFiles + Self.sharedFiles {
            let url = Self.location(of: file)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            files[file] = try Data(contentsOf: url)
        }
        var settings: [String: Any] = [:]
        for key in Self.settingsKeys {
            if let value = UserDefaults.standard.object(forKey: key) { settings[key] = value }
        }
        for key in Self.sharedSettingsKeys {
            if let value = SharedStorage.defaults.object(forKey: key) { settings[key] = value }
        }
        if JSONSerialization.isValidJSONObject(settings),
           let data = try? JSONSerialization.data(withJSONObject: settings, options: [.sortedKeys]) {
            files[Self.settingsFile] = data
        }
        return Backup(createdAt: .now, appVersion: AppVersion.number, device: UIDevice.current.name, files: files)
    }

    /// Called when the app goes to the background. Skips it when nothing changed since the last backup.
    func backUpIfChanged() {
        guard autoBackup, isSetUp else { return }
        // Also when nothing changed, so photos that couldn't be copied last time are tried again.
        backUpPhotos()
        // A file that can't be read now is tried again the next time the app leaves the foreground.
        guard let backup = try? snapshot() else { return }
        guard backup.fingerprint != UserDefaults.standard.string(forKey: Keys.fingerprint) else { return }
        // Finish writing even if the app is suspended right after.
        let task = UIApplication.shared.beginBackgroundTask(withName: "Backup")
        write(backup)
        UIApplication.shared.endBackgroundTask(task)
    }

    func backUpNow() {
        do {
            write(try snapshot())
            backUpPhotos()
        } catch {
            problem = "Couldn't read the data on this iPhone. Unlock it and try again."
        }
    }

    private func write(_ backup: Backup) {
        do {
            let data = try backup.encoded()
            try withFolder { folder in
                try Self.coordinatedWrite(data, to: folder.appending(path: BackupName.fileName(for: backup.createdAt)))
                prune(in: folder)
            }
            lastBackup = backup.createdAt
            UserDefaults.standard.set(backup.createdAt, forKey: Keys.last)
            UserDefaults.standard.set(backup.fingerprint, forKey: Keys.fingerprint)
            problem = nil
        } catch let failure as Failure {
            problem = failure.message
        } catch {
            problem = "Couldn't save the backup. Check there's space in iCloud Drive, or choose the folder again."
        }
        refreshList()
    }

    private func prune(in folder: URL) {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        var dated: [String: Date] = [:]
        for name in names {
            if let date = BackupName.date(of: name) { dated[name] = date }
        }
        for name in BackupRetention.toDelete(dated, now: .now) {
            let url = folder.appending(path: name)
            var error: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &error) { url in
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    // MARK: Restoring

    /// Reads a backup from the folder, downloading it from iCloud first if needed.
    func load(_ entry: Entry) throws -> Backup {
        try withFolder { folder in
            let url = folder.appending(path: entry.name)
            if entry.inCloud { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
            return try Backup.decode(Self.coordinatedRead(url))
        }
    }

    /// Reads a backup file picked in Files.
    func load(fileAt url: URL) throws -> Backup {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        return try Backup.decode(Self.coordinatedRead(url))
    }

    /// Replaces the data on this phone with the backup. What's here now is kept in Documents as
    /// "before-restore.json", so a mistaken restore can be undone. The stores have to be reloaded afterwards.
    func restore(_ backup: Backup) throws {
        // Without the undo copy a mistaken restore can't be taken back, so don't start.
        let current = try snapshot()
        try current.encoded().write(to: Self.beforeRestoreURL, options: .atomic)

        do {
            try Self.replaceFiles(with: backup)
        } catch {
            // Don't leave a mix of restored and old files: put back what was here.
            try? Self.replaceFiles(with: current)
            throw error
        }
        if let data = backup.files[Self.settingsFile],
           let settings = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for key in Self.settingsKeys { if let value = settings[key] { UserDefaults.standard.set(value, forKey: key) } }
            for key in Self.sharedSettingsKeys { if let value = settings[key] { SharedStorage.defaults.set(value, forKey: key) } }
        }
        // The restored data came from a backup: only back up again once something changes.
        if let restored = try? snapshot() { UserDefaults.standard.set(restored.fingerprint, forKey: Keys.fingerprint) }
        // After the fingerprint, so turning photos on here doesn't write another backup.
        isRestoring = true
        includesPhotos = UserDefaults.standard.bool(forKey: Keys.photos)
        isRestoring = false
        restorePhotos()
        problem = nil
    }

    /// Writes the backup's data files. Files the backup doesn't have go back to empty, so the result matches the backup.
    private static func replaceFiles(with backup: Backup) throws {
        for (file, data) in backup.restorable(knownFiles) where file != settingsFile {
            try data.write(to: location(of: file), options: .atomic)
        }
        for file in documentFiles + sharedFiles where backup.files[file] == nil {
            try? FileManager.default.removeItem(at: location(of: file))
        }
    }

    #if APP_STORE
    /// Writes what another phone changed. Only the given files are touched, and a setting that the
    /// merged settings no longer have is removed.
    func applySynced(_ files: [String: Data]) throws {
        for (file, data) in files where Self.knownFiles.contains(file) && file != Self.settingsFile {
            try data.write(to: Self.location(of: file), options: .atomic)
        }
        guard let data = files[Self.settingsFile],
              let settings = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        for key in Self.settingsKeys { UserDefaults.standard.set(settings[key], forKey: key) }
        for key in Self.sharedSettingsKeys { SharedStorage.defaults.set(settings[key], forKey: key) }
    }

    /// When each data file was last written, to decide between two edits of the same thing.
    func modificationDates() -> [String: Date] {
        var dates: [String: Date] = [:]
        for file in Self.documentFiles + Self.sharedFiles {
            let values = try? Self.location(of: file).resourceValues(forKeys: [.contentModificationDateKey])
            dates[file] = values?.contentModificationDate
        }
        // Settings carry no time of their own, so the account's value wins a disagreement.
        dates[Self.settingsFile] = .distantPast
        return dates
    }
    #endif

    private static let beforeRestoreURL = URL.documentsDirectory.appending(path: "before-restore.json")

    /// The data from before the last restore, if there was one.
    func beforeRestore() -> Backup? {
        (try? Data(contentsOf: Self.beforeRestoreURL)).flatMap { try? Backup.decode($0) }
    }

    // MARK: Progress photos

    /// Copies photos the folder doesn't have yet. Photos deleted in the app stay there for older backups.
    private func backUpPhotos() {
        guard includesPhotos, let folder = resolveFolder() else { return }
        let destination = folder.appending(path: PhotoBackup.folderName, directoryHint: .isDirectory)
        copyPhotos(Self.photoNames(), from: BodyStore.photoFolder, to: destination, in: folder,
                   protection: [], done: "in the backup folder")
    }

    /// Brings back the photos the restored measurements refer to and this phone doesn't have.
    private func restorePhotos() {
        let names = Self.photoNames()
        let onPhone = (try? FileManager.default.contentsOfDirectory(atPath: BodyStore.photoFolder.path)) ?? []
        guard !PhotoBackup.missing(names, in: onPhone).isEmpty else { return }
        guard let folder = resolveFolder() else {
            photoNote = "To get your progress photos, choose your backup folder, then restore from it again."
            return
        }
        let source = folder.appending(path: PhotoBackup.folderName, directoryHint: .isDirectory)
        copyPhotos(names, from: source, to: BodyStore.photoFolder, in: folder,
                   protection: .completeFileProtection, done: "on this iPhone")
    }

    /// The photo files body.json refers to.
    private static func photoNames() -> [String] {
        guard let data = try? Data(contentsOf: location(of: "body.json")),
              let log = try? JSONDecoder().decode(BodyLog.self, from: data) else { return [] }
        return log.photos.map(\.fileName)
    }

    /// Copies off the main thread, one batch at a time, so hundreds of photos don't freeze the app.
    private func copyPhotos(_ names: [String], from source: URL, to destination: URL, in folder: URL,
                            protection: Data.WritingOptions, done: String) {
        guard !names.isEmpty else { return }
        let previous = photoWork
        let activity = BackgroundActivity(name: "Progress photos")
        photoNote = "Copying progress photos…"
        photoWork = Task {
            await previous?.value
            let failed = await Task.detached {
                Self.copyMissing(names, from: source, to: destination, in: folder, protection: protection)
            }.value
            photoNote = switch failed {
            case 0: names.count == 1 ? "1 progress photo is \(done)." : "All \(names.count) progress photos are \(done)."
            default: "\(failed) of \(names.count) progress photos couldn't be copied. Keep the old data and try again."
            }
            activity.end()
        }
    }

    /// Returns how many of `names` are still missing from `destination`.
    private nonisolated static func copyMissing(_ names: [String], from source: URL, to destination: URL,
                                                in folder: URL, protection: Data.WritingOptions) -> Int {
        let accessing = folder.startAccessingSecurityScopedResource()
        defer { if accessing { folder.stopAccessingSecurityScopedResource() } }
        try? FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        let present = (try? FileManager.default.contentsOfDirectory(atPath: destination.path)) ?? []
        var failed = 0
        for name in PhotoBackup.missing(names, in: present) {
            do {
                let data = try coordinatedRead(source.appending(path: name))
                try coordinatedWrite(data, to: destination.appending(path: name), options: protection.union(.atomic))
            } catch {
                failed += 1
            }
        }
        return failed
    }

    // MARK: Files

    private struct Failure: Error, Sendable {
        let message: String
        init(_ message: String) { self.message = message }
    }

    private nonisolated static func coordinatedWrite(_ data: Data, to url: URL,
                                                     options: Data.WritingOptions = .atomic) throws {
        var coordinatorError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinatorError) { url in
            do { try data.write(to: url, options: options) } catch { writeError = error }
        }
        if let error = coordinatorError ?? writeError { throw error }
    }

    private nonisolated static func coordinatedRead(_ url: URL) throws -> Data {
        var coordinatorError: NSError?
        var result: Result<Data, Error> = .failure(Failure("Couldn't read the backup."))
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinatorError) { url in
            result = Result { try Data(contentsOf: url) }
        }
        if let coordinatorError { throw coordinatorError }
        return try result.get()
    }
}

/// Background time for a long task. Without an expiration handler iOS kills the app when the
/// time runs out mid-copy; this ends the task instead.
@MainActor
final class BackgroundActivity {
    private var id: UIBackgroundTaskIdentifier = .invalid

    init(name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in self?.end() }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
