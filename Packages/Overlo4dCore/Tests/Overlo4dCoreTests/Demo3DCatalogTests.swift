import Foundation
import Testing
@testable import Overlo4dCore

@Suite struct Demo3DCatalogTests {
    // Raw values of the app's enums (Models.swift and Anatomy.swift), which Core can't import.
    private let groups: Set = ["chest", "back", "shoulders", "biceps", "triceps", "legs", "glutes", "core", "cardio", "fullBody", "other"]
    private let kinds: Set = ["weightReps", "repsOnly", "duration", "weightedBodyweight", "assistedBodyweight", "distanceDuration"]
    private let equipment: Set = ["barbell", "dumbbell", "machine", "cable", "smith", "ezBar", "kettlebell", "band", "bodyweight", "other"]
    private let muscles: Set = ["chest", "frontDelts", "sideDelts", "rearDelts", "biceps", "triceps", "forearms", "abs", "obliques",
                                "traps", "upperBack", "lats", "lowerBack", "glutes", "quads", "hamstrings", "adductors", "calves"]
    private let forces: Set = ["push", "pull", "hold"]
    private let grips: Set = ["overhand", "underhand", "neutral"]

    /// The hand-written built-ins, read from the app's source.
    private func builtInNames() throws -> [String] {
        var root = URL(filePath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let source = try String(contentsOf: root.appending(path: "Sources/Overlo4d/Gym/ExerciseLibrary.swift"), encoding: .utf8)
        return source.split(separator: "\n").compactMap { line in
            let text = line.drop { $0 == " " }
            guard text.hasPrefix("e(\"") else { return nil }
            return String(text.dropFirst(3).prefix { $0 != "\"" })
        }
    }

    @Test func namesAreUniqueAndNewToTheLibrary() throws {
        let builtIns = try builtInNames()
        #expect(builtIns.count >= 129)
        #expect(Demo3DCatalog.additions.count >= 500)
        let names = builtIns + Demo3DCatalog.additions.map(\.name)
        #expect(Set(names.map { $0.lowercased() }).count == names.count)
        // Imports match names by their words in any order, so no two may have the same words.
        for (index, name) in names.enumerated() {
            #expect(WorkoutImport.match(name, in: names) == index, "\(name) reads like an earlier name")
        }
    }

    @Test func valuesAreTheAppsRawValues() {
        for entry in Demo3DCatalog.additions {
            #expect(groups.contains(entry.muscle), "\(entry.name)")
            #expect(kinds.contains(entry.kind), "\(entry.name)")
            #expect(entry.equipment.map(equipment.contains) ?? true, "\(entry.name)")
            #expect(entry.force.map(forces.contains) ?? true, "\(entry.name)")
            #expect(entry.grip.map(grips.contains) ?? true, "\(entry.name)")
            let worked = entry.primary + entry.secondary + entry.tertiary
            // Stretches and drills (group "other") list only stabilisers, so they add no weekly sets; so
            // does shin work, which has no muscle of its own.
            #expect(entry.primary.isEmpty == (entry.muscle == "other" || entry.name.contains("Tibialis")), "\(entry.name)")
            #expect(!worked.isEmpty, "\(entry.name)")
            #expect(worked.allSatisfy(muscles.contains), "\(entry.name)")
            #expect(Set(worked).count == worked.count, "\(entry.name)")
        }
    }

    @Test func everyAdditionHasItsOwnDemo() throws {
        let added = Demo3DCatalog.additions.compactMap { Demo3DCatalog.id(for: $0.name) }
        #expect(added.count == Demo3DCatalog.additions.count)
        #expect(Set(added).count == added.count)
        let builtIn = try builtInNames().compactMap { Demo3DCatalog.id(for: $0) }
        #expect(Set(added).isDisjoint(with: builtIn))
        #expect((added + builtIn).allSatisfy { $0.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil })
    }

    @Test func builtInsUseTheSameMovement() {
        #expect(Demo3DCatalog.id(for: "bench press (BARBELL)") == "barbell-bench-press")
        #expect(Demo3DCatalog.id(for: "Squats") == "bodyweight-squat")
        #expect(Demo3DCatalog.id(for: "Romanian Deadlift (Dumbbell)") == nil)
        #expect(Demo3DCatalog.id(for: "Walking") == nil)
        #expect(Demo3DCatalog.id(for: "My own lift") == nil)
    }
}
