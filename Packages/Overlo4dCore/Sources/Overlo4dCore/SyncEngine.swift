import Foundation

/// A record as the server stores it: an opaque ID, its version and encrypted bytes.
public struct SealedRecord: Codable, Equatable, Sendable {
    public var id: String
    /// The server's running number for the account; larger is later.
    public var version: Int
    public var data: Data

    public init(id: String, version: Int, data: Data) {
        self.id = id
        self.version = version
        self.data = data
    }
}

/// A change to send. `baseVersion` is the version it was made from, 0 for a new record.
public struct SyncPush: Codable, Equatable, Sendable {
    public var id: String
    public var baseVersion: Int
    public var data: Data

    public init(id: String, baseVersion: Int, data: Data) {
        self.id = id
        self.baseVersion = baseVersion
        self.data = data
    }
}

public protocol SyncTransport: Sendable {
    /// Records changed after `version`, oldest first. An empty result means there are no more.
    func pull(after version: Int) async throws -> [SealedRecord]
    /// Stores the changes whose base version is still current. Returns the new versions of those, by ID.
    func push(_ changes: [SyncPush]) async throws -> [String: Int]
}

public protocol SyncCipher: Sendable {
    /// The server's name for a record, which must not reveal what or when it is.
    func recordID(for key: String) -> String
    func seal(_ data: Data, id: String) throws -> Data
    func open(_ data: Data, id: String) throws -> Data
}

/// What this phone last agreed on with the account. Kept between syncs.
public struct SyncJournal: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var version: Int
        /// Fingerprint of the value; nil for a deleted record.
        public var hash: String?
    }

    /// A record this phone couldn't use yet, such as one naming an exercise from a newer app version.
    struct Held: Codable, Equatable, Sendable {
        var version: Int
        var value: Data?
        var changedAt: Date
    }

    var cursor = 0
    var entries: [String: Entry] = [:]
    var held: [String: Held] = [:]

    public init() {}

    /// Whether this phone has synced with the account before.
    public var isEmpty: Bool { cursor == 0 && entries.isEmpty }
}

public enum SyncError: Error, Equatable {
    /// A data file exists but can't be read, so nothing in it may count as deleted.
    case unreadable(file: String)
    /// A file that was synced before is gone.
    case missing(file: String)
    /// So much is gone from a file that it needs a yes before it is removed everywhere.
    case massDeletion(file: String, count: Int)
    /// The account has data from a newer version of the app.
    case updateRequired
    /// The encryption key doesn't open the account's data.
    case wrongKey
}

public struct SyncResult: Sendable {
    public var journal: SyncJournal
    /// Files to write, already merged.
    public var files: [String: Data]
    /// This phone's values that lost to a newer edit elsewhere, so they can be kept aside.
    public var replaced: [String: Data]
    public var sent: Int
    public var received: Int
    /// Records waiting for an app update.
    public var held: Int
    /// Records written into `files`.
    public var receivedKeys: Set<String>

    /// The journal to keep when `files` can't be written after all, because the phone's data changed
    /// while syncing. What was sent still counts; what was received is fetched again next time.
    public func journalWithoutReceived(previous: SyncJournal) -> SyncJournal {
        var journal = journal
        journal.cursor = previous.cursor
        journal.held = previous.held
        for key in receivedKeys { journal.entries[key] = previous.entries[key] }
        return journal
    }
}

public struct SyncEngine: Sendable {
    let transport: any SyncTransport
    let cipher: any SyncCipher

    /// Deleting more than this many records of a file, and more than half of them, needs a yes.
    public static let massDeletionLimit = 20
    private static let pushBatch = 200
    private static let maxRounds = 3

    public init(transport: any SyncTransport, cipher: any SyncCipher) {
        self.transport = transport
        self.cipher = cipher
    }

    private struct Envelope: Codable {
        var key: String
        var value: Data?
        var schema: Int
        var changedAt: Date
    }

    /// Brings `files` and the account up to date with each other.
    ///
    /// - Parameters:
    ///   - files: the data files as they are on the phone, by name.
    ///   - changedAt: when each file was last written, used to decide between two edits of one record.
    ///   - journal: what was agreed last time.
    ///   - allowMassDeletion: set after the user has confirmed a large removal.
    public func sync(files: [String: Data], changedAt: [String: Date], journal: SyncJournal,
                     allowMassDeletion: Bool = false, now: Date = .now) async throws -> SyncResult {
        var documents = try SyncDocuments(data: files)
        var journal = journal
        var replaced: [String: Data] = [:]
        var sent = 0
        var receivedKeys: Set<String> = []

        try checkMissing(files: documents, journal: journal)
        var aliases = SyncAliases(files: documents.files)
        var local = try documents.records(aliases: aliases)
        if !allowMassDeletion { try checkMassDeletion(local: local, journal: journal) }

        for _ in 0..<Self.maxRounds {
            var incoming = journal.held
            for record in try await pullAll(after: journal.cursor) {
                let envelope = try openEnvelope(record)
                journal.cursor = max(journal.cursor, record.version)
                incoming[envelope.key] = .init(version: record.version, value: envelope.value, changedAt: envelope.changedAt)
            }

            for (key, remote) in incoming.sorted(by: { $0.key < $1.key }) {
                journal.held[key] = nil
                let entry = journal.entries[key]
                // Our own earlier change coming back.
                if let entry, remote.version <= entry.version { continue }
                let mine = local[key]
                let remoteHash = remote.value.map(Self.hash)
                let agreed = SyncJournal.Entry(version: remote.version, hash: remoteHash)
                if mine.map(Self.hash) == remoteHash {
                    journal.entries[key] = agreed
                    continue
                }
                let editedHere = mine.map(Self.hash) != entry?.hash
                if editedHere, keepsLocal(mine: mine, remote: remote, isNew: entry == nil, changedAt: changedAt[SyncKey(key)?.file ?? ""] ?? now) {
                    // Sent below, on top of the version just seen.
                    journal.entries[key] = agreed
                    continue
                }
                guard documents.apply(key, value: remote.value, aliases: &aliases) else {
                    journal.held[key] = remote
                    continue
                }
                if editedHere, let mine { replaced[key] = mine }
                local[key] = remote.value
                journal.entries[key] = agreed
                receivedKeys.insert(key)
            }

            let changes = try pending(local: local, journal: journal, changedAt: changedAt, now: now)
            if changes.isEmpty { break }
            var rejected = false
            for start in stride(from: 0, to: changes.count, by: Self.pushBatch) {
                let batch = Array(changes[start..<min(start + Self.pushBatch, changes.count)])
                let accepted = try await transport.push(batch.map(\.push))
                for change in batch {
                    guard let version = accepted[change.push.id] else { rejected = true; continue }
                    journal.entries[change.key] = .init(version: version, hash: change.hash)
                    sent += 1
                }
            }
            // Someone else wrote in between: pull their change and decide again.
            if !rejected { break }
        }

        return SyncResult(journal: journal, files: try documents.changedData(), replaced: replaced,
                          sent: sent, received: receivedKeys.count, held: journal.held.count, receivedKeys: receivedKeys)
    }

    private func keepsLocal(mine: Data?, remote: SyncJournal.Held, isNew: Bool, changedAt: Date) -> Bool {
        // Never synced on this phone: the account's value wins, so a new phone's defaults can't replace
        // it. A deletion elsewhere doesn't take away something this phone has.
        if isNew { return remote.value == nil }
        // An edit beats a deletion.
        if mine == nil { return false }
        if remote.value == nil { return true }
        return changedAt > remote.changedAt
    }

    private struct Change {
        var key: String
        var hash: String?
        var push: SyncPush
    }

    private func pending(local: [String: Data], journal: SyncJournal, changedAt: [String: Date], now: Date) throws -> [Change] {
        let keys = Set(local.keys).union(journal.entries.keys)
        return try keys.sorted().compactMap { key in
            let value = local[key]
            let hash = value.map(Self.hash)
            let entry = journal.entries[key]
            guard hash != entry?.hash, journal.held[key] == nil else { return nil }
            let id = cipher.recordID(for: key)
            let time = changedAt[SyncKey(key)?.file ?? ""] ?? now
            let envelope = Envelope(key: key, value: value, schema: SyncSchema.version, changedAt: time)
            let data = try cipher.seal(JSONEncoder().encode(envelope), id: id)
            return Change(key: key, hash: hash, push: SyncPush(id: id, baseVersion: entry?.version ?? 0, data: data))
        }
    }

    private func pullAll(after version: Int) async throws -> [SealedRecord] {
        var cursor = version
        var records: [SealedRecord] = []
        while true {
            let page = try await transport.pull(after: cursor)
            guard let last = page.map(\.version).max(), last > cursor else { return records }
            records += page
            cursor = last
        }
    }

    private func openEnvelope(_ record: SealedRecord) throws -> Envelope {
        guard let data = try? cipher.open(record.data, id: record.id),
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else { throw SyncError.wrongKey }
        guard envelope.schema <= SyncSchema.version else { throw SyncError.updateRequired }
        return envelope
    }

    private func checkMissing(files: SyncDocuments, journal: SyncJournal) throws {
        for (key, entry) in journal.entries where entry.hash != nil {
            guard let file = SyncKey(key)?.file, files.files[file] == nil else { continue }
            throw SyncError.missing(file: file)
        }
    }

    private func checkMassDeletion(local: [String: Data], journal: SyncJournal) throws {
        var known: [String: Int] = [:]
        var gone: [String: Int] = [:]
        for (key, entry) in journal.entries where entry.hash != nil && journal.held[key] == nil {
            guard let file = SyncKey(key)?.file else { continue }
            known[file, default: 0] += 1
            if local[key] == nil { gone[file, default: 0] += 1 }
        }
        for (file, count) in gone.sorted(by: { $0.key < $1.key })
        where count > Self.massDeletionLimit && count * 2 > (known[file] ?? 0) {
            throw SyncError.massDeletion(file: file, count: count)
        }
    }

    private static func hash(_ data: Data) -> String {
        Backup.fingerprint(["": data])
    }
}
