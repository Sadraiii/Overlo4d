import SwiftUI
import Overlo4dKit
import UserNotifications

/// The peptide tracker moved to its own app, Vialog (December 2026). What stays here is the way
/// out: export the old peptides.json so Vialog can import it, then remove it from Overlo4d.
/// The file is never read or changed here, only shared or deleted.
enum PeptideHandover {
    static let fileURL = URL.documentsDirectory.appending(path: "peptides.json")
    /// Overlo4d planned up to 24 peptide reminders with these ids before the move.
    private static let reminderIDs = (0..<24).map { "pep.\($0)" }

    static var hasData: Bool { FileManager.default.fileExists(atPath: fileURL.path) }

    /// Removes reminders the old tracker left scheduled; Vialog plans its own.
    static func clearOldReminders() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: reminderIDs)
    }

    static func exportFile() -> ExportFile? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        return ExportFile(data: data, name: "Peptides \(stamp)", kind: .json)
    }

    static func remove() throws {
        try FileManager.default.removeItem(at: fileURL)
    }
}

/// Settings › Private: shown only while old peptide data is still on the phone.
struct PeptideSettingsSection: View {
    @State private var hasData = PeptideHandover.hasData
    @State private var confirmingRemove = false
    @State private var removeFailed = false

    var body: some View {
        if hasData {
            VStack(alignment: .leading, spacing: 12) {
                Text("Private").eyebrow(11.5)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Peptides moved to Vialog").font(Typo.body(15, .semibold))
                    Text("Export your peptide data, then import the file in Vialog. Once it's there, remove it from Overlo4d.")
                        .font(Typo.body(13.5))
                        .foregroundStyle(Theme.ink2)
                    if let file = PeptideHandover.exportFile() {
                        ShareLink(item: file, preview: SharePreview(file.name)) {
                            Label("Export peptide data", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.smallOutline)
                    }
                    Button("Remove from Overlo4d", systemImage: "trash", role: .destructive) { confirmingRemove = true }
                        .font(Typo.body(14, .semibold))
                        .foregroundStyle(Theme.danger)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: 14, cornerRadius: 18)
            }
            .confirmationDialog("Remove peptide data from Overlo4d?", isPresented: $confirmingRemove, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    do {
                        try PeptideHandover.remove()
                        hasData = false
                    } catch {
                        removeFailed = true
                    }
                }
            } message: {
                Text("Export it and import it in Vialog first. This can't be undone.")
            }
            .alert("Couldn't remove the file", isPresented: $removeFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Try again after restarting Overlo4d.")
            }
        }
    }
}
