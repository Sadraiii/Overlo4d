import Foundation

/// Reading the app's data files, and safety copies of them.
public enum StoreFile {
    public enum Loaded<Value> {
        case value(Value)
        /// No file yet, or one that isn't valid and has been set aside.
        case empty
        /// The file is there but can't be read right now, as when the phone is locked. It must not be
        /// overwritten; read it again later.
        case unreadable
    }

    public static func load<Value: Decodable>(_ type: Value.Type, from file: URL) -> Loaded<Value> {
        let raw: Data
        do {
            raw = try Data(contentsOf: file)
        } catch {
            return FileManager.default.fileExists(atPath: file.path) ? .unreadable : .empty
        }
        if let value = try? JSONDecoder().decode(type, from: raw) { return .value(value) }
        // Kept for recovery instead of being overwritten by the next save.
        setAside(file, stamp: String(Int(Date.now.timeIntervalSince1970)))
        return .empty
    }

    /// Copies `file` to `backup` unless the backup already exists. Returns whether a copy was made.
    @discardableResult
    public static func backUpOnce(_ file: URL, to backup: URL) -> Bool {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: file.path), !fileManager.fileExists(atPath: backup.path) else { return false }
        return (try? fileManager.copyItem(at: file, to: backup)) != nil
    }

    /// Moves a file that couldn't be read out of the way, so saving fresh data doesn't overwrite it.
    /// "gym.json" becomes "gym-unreadable-<stamp>.json". Returns the new location.
    @discardableResult
    public static func setAside(_ file: URL, stamp: String) -> URL? {
        let name = "\(file.deletingPathExtension().lastPathComponent)-unreadable-\(stamp)"
        let target = file.deletingLastPathComponent().appendingPathComponent(name).appendingPathExtension(file.pathExtension)
        return (try? FileManager.default.moveItem(at: file, to: target)) != nil ? target : nil
    }
}
