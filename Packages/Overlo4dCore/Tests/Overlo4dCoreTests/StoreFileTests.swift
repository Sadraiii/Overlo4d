import Foundation
import Testing
@testable import Overlo4dCore

private func scratchDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("overlo4d-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func text(_ url: URL) throws -> String {
    try String(contentsOf: url, encoding: .utf8)
}

@Suite struct StoreFileTests {
    @Test func backUpOnceKeepsTheFirstCopy() throws {
        let folder = try scratchDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("gym.json")
        let backup = folder.appendingPathComponent("gym-before-0.6.json")

        try "0.5 data".write(to: file, atomically: true, encoding: .utf8)
        #expect(StoreFile.backUpOnce(file, to: backup))
        try "0.6 data".write(to: file, atomically: true, encoding: .utf8)
        #expect(!StoreFile.backUpOnce(file, to: backup))
        #expect(try text(backup) == "0.5 data")
    }

    @Test func backUpOnceWithoutAFileDoesNothing() throws {
        let folder = try scratchDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let backup = folder.appendingPathComponent("gym-before-0.6.json")

        #expect(!StoreFile.backUpOnce(folder.appendingPathComponent("gym.json"), to: backup))
        #expect(!FileManager.default.fileExists(atPath: backup.path))
    }

    @Test func setAsideMovesAnUnreadableFileOutOfTheWay() throws {
        let folder = try scratchDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("gym.json")
        try "not json".write(to: file, atomically: true, encoding: .utf8)

        let moved = try #require(StoreFile.setAside(file, stamp: "1700000000"))
        #expect(moved.lastPathComponent == "gym-unreadable-1700000000.json")
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(try text(moved) == "not json")
    }
}

struct StoreFileLoadTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private var file: URL { folder.appendingPathComponent("sleep.json") }

    private func load() -> StoreFile.Loaded<[Int]> { StoreFile.load([Int].self, from: file) }

    @Test func aMissingFileIsEmpty() {
        guard case .empty = load() else { Issue.record("expected empty"); return }
    }

    @Test func aGoodFileIsRead() throws {
        try Data("[1,2]".utf8).write(to: file)
        guard case .value(let value) = load() else { Issue.record("expected a value"); return }
        #expect(value == [1, 2])
    }

    @Test func aDamagedFileIsSetAside() throws {
        try Data("nonsense".utf8).write(to: file)
        guard case .empty = load() else { Issue.record("expected empty"); return }
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names.count == 1 && names[0].hasPrefix("sleep-unreadable-"))
    }

    /// A locked phone: the file exists but reading fails. A folder in its place does the same here.
    @Test func aFileThatCannotBeOpenedIsLeftInPlace() throws {
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        guard case .unreadable = load() else { Issue.record("expected unreadable"); return }
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}
