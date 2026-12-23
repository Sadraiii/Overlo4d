import Foundation
import Observation
import Overlo4dCore

/// The private peptide tracker's data. It lives in its own file (peptides.json) and is created
/// only while the tracker is open, so nothing else in the app reads it: not the widgets, the
/// coach, the iCloud backup or search. Export and import are done from inside the tracker.
@MainActor
@Observable
final class PeptideStore {
    private(set) var data: PeptideData
    static let fileURL = URL.documentsDirectory.appending(path: "peptides.json")

    init() {
        var data = PeptideData()
        if let raw = try? Data(contentsOf: Self.fileURL) {
            if let decoded = try? PeptideData.decode(raw) {
                data = decoded
            } else {
                StoreFile.setAside(Self.fileURL, stamp: String(Int(Date.now.timeIntervalSince1970)))
            }
        }
        self.data = data
        // An earlier build could set a PIN; clear what it left in the Keychain.
        Keychain.delete("peptides.pin")
    }

    private func save() {
        guard let encoded = try? data.encoded() else { return }
        try? encoded.write(to: Self.fileURL, options: [.atomic, .completeFileProtection])
    }

    private func change(_ body: (inout PeptideData) -> Void) {
        body(&data)
        save()
        PeptideReminders.reschedule(data)
    }

    // MARK: Profiles and log

    func profile(_ id: UUID) -> PeptideProfile? { data.profile(id) }

    func save(_ profile: PeptideProfile, vialBefore: PeptideProfile? = nil) {
        change { $0.save(profile, now: .now, vialBefore: vialBefore) }
    }
    func deleteProfile(_ id: UUID) { change { $0.deleteProfile(id) } }
    func startNewVial(_ id: UUID) { change { $0.startNewVial(id, now: .now) } }

    @discardableResult
    func log(_ id: UUID, at date: Date, site: InjectionSite?, notes: String, units: Double? = nil, feeling: Int? = nil) -> Bool {
        var logged = false
        change { logged = $0.log(id, at: date, site: site, notes: notes, units: units, feeling: feeling) != nil }
        return logged
    }

    func deleteLog(_ id: UUID) { change { $0.deleteLog(id) } }

    func dueToday(_ profile: PeptideProfile) -> Int { data.dueToday(profile, now: .now) }

    // MARK: Export and import

    func exportFile() -> ExportFile? {
        guard let encoded = try? data.encoded() else { return nil }
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        return ExportFile(data: encoded, name: "Peptides \(stamp)", kind: .json)
    }

    /// Reads a file picked in Files.
    func read(fileAt url: URL) throws -> PeptideData {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        return try PeptideData.decode(Data(contentsOf: url))
    }

    func importData(_ imported: PeptideData, replacing: Bool) {
        change {
            if replacing {
                $0 = PeptideData(profiles: imported.profiles, logs: imported.logs)
            } else {
                $0.merge(imported)
            }
        }
        // A new install hasn't been asked yet, and imported reminders would never show.
        if data.profiles.contains(where: { $0.reminderMinutes != nil }) { PeptideReminders.requestPermission() }
    }

    /// Removes every profile and entry.
    func eraseEverything() {
        data = PeptideData()
        try? FileManager.default.removeItem(at: Self.fileURL)
        PeptideReminders.reschedule(data)
    }
}
