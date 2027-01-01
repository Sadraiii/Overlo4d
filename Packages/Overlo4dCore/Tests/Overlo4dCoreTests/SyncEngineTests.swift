import Foundation
import Testing
@testable import Overlo4dCore

/// The server's rules, in memory: a push is taken only when its base version is still current.
private actor FakeServer: SyncTransport {
    private(set) var records: [String: SealedRecord] = [:]
    private var version = 0
    private var beforePush: (@Sendable () async -> Void)?

    func pull(after cursor: Int) async throws -> [SealedRecord] {
        Array(records.values.filter { $0.version > cursor }.sorted { $0.version < $1.version }.prefix(7))
    }

    func push(_ changes: [SyncPush]) async throws -> [String: Int] {
        if let hook = beforePush {
            beforePush = nil
            await hook()
        }
        var accepted: [String: Int] = [:]
        for change in changes where records[change.id]?.version ?? 0 == change.baseVersion {
            version += 1
            records[change.id] = SealedRecord(id: change.id, version: version, data: change.data)
            accepted[change.id] = version
        }
        return accepted
    }

    func interrupt(with hook: @escaping @Sendable () async -> Void) { beforePush = hook }
}

private struct PlainCipher: SyncCipher {
    var secret = "k"
    func recordID(for key: String) -> String { Data(key.utf8).base64EncodedString() }
    func seal(_ data: Data, id: String) throws -> Data { Data(secret.utf8) + data }
    func open(_ data: Data, id: String) throws -> Data {
        guard data.starts(with: Data(secret.utf8)) else { throw SyncError.wrongKey }
        return data.dropFirst(secret.utf8.count)
    }
}

/// A phone: its files and journal, and one clock tick per edit.
private final class Phone: @unchecked Sendable {
    var files: [String: Data] = [:]
    var changedAt: [String: Date] = [:]
    var journal = SyncJournal()

    func write(_ name: String, _ json: String, at minute: Double = 0) {
        files[name] = Data(json.utf8)
        changedAt[name] = Date(timeIntervalSince1970: minute * 60)
    }

    func object(_ name: String) -> [String: Any] {
        files[name].flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }

    func list(_ name: String, _ section: String) -> [[String: Any]] {
        object(name)[section] as? [[String: Any]] ?? []
    }

    func names(_ section: String = "routines") -> [String] {
        list("gym.json", section).compactMap { $0["name"] as? String }.sorted()
    }

    @discardableResult
    func sync(_ server: FakeServer, cipher: PlainCipher = PlainCipher(), allowMassDeletion: Bool = false) async throws -> SyncResult {
        let result = try await SyncEngine(transport: server, cipher: cipher)
            .sync(files: files, changedAt: changedAt, journal: journal, allowMassDeletion: allowMassDeletion)
        files.merge(result.files) { _, new in new }
        journal = result.journal
        return result
    }
}

private func gym(plans: [(String, String)] = [], exercises: String = "", workouts: String = "") -> String {
    let routines = plans.map { #"{"id":"\#($0.0)","name":"\#($0.1)","exercises":[]}"# }.joined(separator: ",")
    return #"{"exercises":[\#(exercises)],"workouts":[\#(workouts)],"routines":[\#(routines)]}"#
}

private func builtIn(_ id: String, _ name: String) -> String {
    #"{"id":"\#(id)","name":"\#(name)","libraryKey":"\#(name.lowercased())","isCustom":false}"#
}

private func workout(_ id: String, exercise: String) -> String {
    #"{"id":"\#(id)","name":"Push","exercises":[{"id":"e","exerciseID":"\#(exercise)","sets":[]}]}"#
}

/// Two phones that already share one plan.
private func pair() async throws -> (FakeServer, Phone, Phone) {
    let server = FakeServer()
    let (a, b) = (Phone(), Phone())
    a.write("gym.json", gym(plans: [("1", "Legs")]))
    try await a.sync(server)
    try await b.sync(server)
    return (server, a, b)
}

@Suite struct SyncEngineTests {
    @Test func aNewPhoneReceivesEverything() async throws {
        let (_, _, b) = try await pair()
        #expect(b.names() == ["Legs"])
    }

    @Test func syncingAgainSendsAndChangesNothing() async throws {
        let (server, a, b) = try await pair()
        for phone in [a, b] {
            let result = try await phone.sync(server)
            #expect(result.sent == 0)
            #expect(result.files.isEmpty)
        }
    }

    @Test func recordsAddedOnBothPhonesAreBothKept() async throws {
        let (server, a, b) = try await pair()
        a.write("gym.json", gym(plans: [("1", "Legs"), ("2", "Push")]))
        b.write("gym.json", gym(plans: [("1", "Legs"), ("3", "Pull")]))
        try await a.sync(server)
        try await b.sync(server)
        try await a.sync(server)
        #expect(a.names() == ["Legs", "Pull", "Push"])
        #expect(b.names() == ["Legs", "Pull", "Push"])
    }

    @Test(arguments: [(5.0, 9.0, "Second"), (9.0, 5.0, "First")])
    func theNewerEditWins(first: Double, second: Double, winner: String) async throws {
        let (server, a, b) = try await pair()
        a.write("gym.json", gym(plans: [("1", "First")]), at: first)
        b.write("gym.json", gym(plans: [("1", "Second")]), at: second)
        try await a.sync(server)
        let result = try await b.sync(server)
        try await a.sync(server)
        #expect(a.names() == [winner])
        #expect(b.names() == [winner])
        #expect(result.replaced.count == (winner == "First" ? 1 : 0))
    }

    @Test func anEditBeatsADeletionInEitherOrder() async throws {
        for deleteFirst in [true, false] {
            let (server, a, b) = try await pair()
            a.write("gym.json", gym(), at: 9)
            b.write("gym.json", gym(plans: [("1", "Heavy legs")]), at: 5)
            for phone in deleteFirst ? [a, b, a] : [b, a, b] { try await phone.sync(server) }
            #expect(a.names() == ["Heavy legs"])
            #expect(b.names() == ["Heavy legs"])
        }
    }

    @Test func deletionsReachTheOtherPhone() async throws {
        let (server, a, b) = try await pair()
        a.write("gym.json", gym())
        try await a.sync(server)
        try await b.sync(server)
        #expect(b.names() == [])
    }

    @Test func builtInExercisesKeepEachPhonesOwnIDs() async throws {
        let server = FakeServer()
        let (a, b) = (Phone(), Phone())
        a.write("gym.json", gym(exercises: builtIn("A-BENCH", "Bench Press"), workouts: workout("w", exercise: "A-BENCH")))
        b.write("gym.json", gym(exercises: builtIn("B-BENCH", "Bench Press")))
        try await a.sync(server)
        try await b.sync(server)
        let exercises = b.list("gym.json", "workouts").first?["exercises"] as? [[String: Any]]
        #expect(exercises?.first?["exerciseID"] as? String == "B-BENCH")
        #expect(b.list("gym.json", "exercises").count == 1)
        #expect(try await b.sync(server).sent == 0)
    }

    @Test func customExercisesAndPinnedNotesTravel() async throws {
        let server = FakeServer()
        let (a, b) = (Phone(), Phone())
        a.write("gym.json", #"{"exercises":[\#(builtIn("A-SQ", "Squat")),{"id":"C","name":"Sled","isCustom":true}],"workouts":[],"routines":[],"exerciseNotes":{"A-SQ":"Pin 4"}}"#)
        b.write("gym.json", gym(exercises: builtIn("B-SQ", "Squat")))
        try await a.sync(server)
        try await b.sync(server)
        #expect(b.names("exercises") == ["Sled", "Squat"])
        #expect(b.object("gym.json")["exerciseNotes"] as? [String: String] == ["B-SQ": "Pin 4"])
    }

    @Test func aRecordForAnUnknownExerciseWaitsForAnUpdate() async throws {
        let server = FakeServer()
        let (a, b) = (Phone(), Phone())
        a.write("gym.json", gym(exercises: builtIn("A-NEW", "New Lift"), workouts: workout("w", exercise: "A-NEW")))
        b.write("gym.json", gym())
        try await a.sync(server)
        let waiting = try await b.sync(server)
        #expect(waiting.held == 1)
        #expect(b.list("gym.json", "workouts").isEmpty)
        #expect(waiting.sent == 0)

        b.write("gym.json", gym(exercises: builtIn("B-NEW", "New Lift")))
        #expect(try await b.sync(server).held == 0)
        #expect(b.list("gym.json", "workouts").count == 1)
    }

    @Test func partsThatStayOnThePhoneAreNeverSentOrChanged() async throws {
        let server = FakeServer()
        let (a, b) = (Phone(), Phone())
        a.write("food.json", #"{"water":{"2026-12-01":3},"recents":["a"],"fasting":{"planHours":18,"history":[{"id":"f1"}]}}"#)
        b.write("food.json", #"{"water":{"2026-12-02":5},"recents":["b"],"fasting":{"planHours":16,"history":[{"id":"f2"}]}}"#)
        try await a.sync(server)
        try await b.sync(server)
        let food = b.object("food.json")
        #expect(food["water"] as? [String: Int] == ["2026-12-01": 3, "2026-12-02": 5])
        #expect(food["recents"] as? [String] == ["b"])
        let fasting = try #require(food["fasting"] as? [String: Any])
        #expect(fasting["planHours"] as? Int == 18)
        #expect((fasting["history"] as? [[String: Any]])?.count == 2)
    }

    @Test func windDownStepsMatchByTitle() async throws {
        let server = FakeServer()
        let (a, b) = (Phone(), Phone())
        a.write("sleep.json", #"{"logs":[],"checkIns":{},"steps":[{"id":"A1","title":"Dim the lights"},{"id":"A2","title":"Tea"}],"stepsDone":{"2026-12-01":["A2","A1"]}}"#)
        b.write("sleep.json", #"{"logs":[],"checkIns":{},"steps":[{"id":"B1","title":"Dim the lights"}],"stepsDone":{}}"#)
        try await a.sync(server)
        try await b.sync(server)
        let steps = b.list("sleep.json", "steps")
        #expect(steps.count == 2)
        let tea = try #require(steps.first { $0["title"] as? String == "Tea" }?["id"] as? String)
        #expect(UUID(uuidString: tea) != nil)
        let done = (b.object("sleep.json")["stepsDone"] as? [String: [String]])?["2026-12-01"] ?? []
        #expect(Set(done) == ["B1", tea])
    }

    @Test func aFileThatCannotBeReadStopsTheSync() async throws {
        let (server, a, _) = try await pair()
        a.write("gym.json", "{broken")
        await #expect(throws: SyncError.unreadable(file: "gym.json")) { try await a.sync(server) }
    }

    @Test func aVanishedFileIsNotADeletion() async throws {
        let (server, a, _) = try await pair()
        a.files["gym.json"] = nil
        await #expect(throws: SyncError.missing(file: "gym.json")) { try await a.sync(server) }
    }

    @Test func aLargeRemovalNeedsAYes() async throws {
        let server = FakeServer()
        let a = Phone()
        a.write("gym.json", gym(plans: (1...30).map { ("\($0)", "Plan \($0)") }))
        try await a.sync(server)
        a.write("gym.json", gym())
        await #expect(throws: SyncError.massDeletion(file: "gym.json", count: 30)) { try await a.sync(server) }
        #expect(try await a.sync(server, allowMassDeletion: true).sent == 30)
    }

    @Test func aChangeMadeDuringTheSyncIsNotOverwritten() async throws {
        let (server, a, b) = try await pair()
        a.write("gym.json", gym(plans: [("1", "From A")]), at: 5)
        b.write("gym.json", gym(plans: [("1", "From B")]), at: 9)
        // B's change lands after A has pulled and before A pushes.
        await server.interrupt { try? await b.sync(server) }
        try await a.sync(server)
        #expect(a.names() == ["From B"])
    }

    @Test func aResultThatCouldNotBeWrittenIsFetchedAgain() async throws {
        let (server, a, b) = try await pair()
        a.write("gym.json", gym(plans: [("1", "From A"), ("2", "New")]))
        try await a.sync(server)
        let discarded = try await SyncEngine(transport: server, cipher: PlainCipher())
            .sync(files: b.files, changedAt: b.changedAt, journal: b.journal)
        b.journal = discarded.journalWithoutReceived(previous: b.journal)
        let retried = try await b.sync(server)
        #expect(b.names() == ["From A", "New"])
        #expect(retried.sent == 0)
    }

    @Test func anotherKeyCannotReadTheAccount() async throws {
        let (server, _, _) = try await pair()
        await #expect(throws: SyncError.wrongKey) { try await Phone().sync(server, cipher: PlainCipher(secret: "other")) }
    }
}
