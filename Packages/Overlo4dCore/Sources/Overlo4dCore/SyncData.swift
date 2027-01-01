import Foundation

/// How the app's data files are cut into records that can be synced one by one.
///
/// Records are read from and written into the JSON files themselves, so parts that stay on the phone
/// are never touched and the stores need no changes of their own.
public enum SyncSchema {
    /// Bump when a data file gains a field or changes shape. A phone running an older version would drop
    /// what it doesn't know when it saves, so sync stops there until the app is updated.
    public static let version = 1

    public enum Shape: Sendable, Equatable {
        /// An array of objects, each identified by the given field.
        case list(id: String)
        /// An object: one record per key.
        case map
    }

    struct File: Sendable {
        /// Sections synced record by record, by their path inside the file ("fasting.history").
        var sections: [String: Shape] = [:]
        /// Top-level keys that never leave the phone.
        var local: Set<String> = []
        /// What the app needs to find in a file it has never written.
        var empty = "{}"
    }

    static let files: [String: File] = [
        "gym.json": File(
            sections: ["exercises": .list(id: "id"), "workouts": .list(id: "id"), "routines": .list(id: "id"),
                       "exerciseNotes": .map, "cardio": .list(id: "id"), "liftGoals": .list(id: "id"),
                       "muscleTargets": .map],
            local: ["activeWorkout"],
            empty: #"{"exercises":[],"workouts":[],"routines":[]}"#
        ),
        "food.json": File(
            sections: ["entries": .list(id: "id"), "customFoods": .list(id: "id"), "savedMeals": .list(id: "id"),
                       "recipes": .list(id: "id"), "favorites": .list(id: "id"), "water": .map, "weights": .map, "dayGoals": .map,
                       "fasting.history": .list(id: "id")],
            // Lookup caches, energy read from Apple Health, and a switch that needs Health access here.
            local: ["recents", "scanned", "exercise", "savesToHealth"]
        ),
        "sleep.json": File(
            sections: ["logs": .list(id: "id"), "checkIns": .map, "steps": .list(id: "id"), "stepsDone": .map],
            local: ["nightStarted"],
            empty: #"{"logs":[],"checkIns":{},"steps":[],"stepsDone":{}}"#
        ),
        // Photos stay out: their files aren't synced, so their entries would point at nothing.
        "body.json": File(sections: ["entries": .list(id: "day")], local: ["photos"]),
        "programs.json": File(sections: ["programs": .list(id: "id")], empty: #"{"programs":[]}"#),
        "reps.json": File(sections: ["exercises": .list(id: "id"), "entries": .list(id: "id")]),
        // Choices that are about this phone rather than the person.
        "settings.json": File(local: ["changelog.seenVersion", "recap.dismissedWeek", "backup.photos",
                                      "healthSavesWorkouts", "liveActivity.enabled"]),
    ]

    public static var fileNames: Set<String> { Set(files.keys) }
}

/// Which record: a file, a section in it (empty for a single top-level value) and an identifier.
struct SyncKey: Hashable {
    var file: String
    var section: String
    var id: String

    var string: String { "\(file)/\(section)/\(id)" }

    init(file: String, section: String, id: String) {
        self.file = file
        self.section = section
        self.id = id
    }

    init?(_ string: String) {
        let parts = string.split(separator: "/", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        self.init(file: String(parts[0]), section: String(parts[1]), id: String(parts[2]))
    }
}

/// Exercise and wind-down step IDs are random on every install. Records use a shared name for the ones
/// every phone creates for itself, so the same thing matches across phones.
struct SyncAliases {
    private(set) var aliasByID: [String: String] = [:]
    private(set) var idByAlias: [String: String] = [:]

    /// Marks an alias in a record; a record that still has one after translation can't be used here.
    static let builtInPrefix = "@exercise:"
    static let repPrefix = "@rep:"
    static let stepPrefix = "@step:"

    init(files: [String: [String: Any]]) {
        for exercise in files["gym.json"]?["exercises"] as? [[String: Any]] ?? [] where !Self.isCustom(exercise) {
            guard let id = exercise["id"] as? String, let name = exercise["name"] as? String else { continue }
            add(id, Self.builtInPrefix + (exercise["libraryKey"] as? String ?? name.lowercased()))
        }
        let defaultReps = Set(["push-ups", "pull-ups", "chin-ups", "squats", "sit-ups", "dips"])
        for exercise in files["reps.json"]?["exercises"] as? [[String: Any]] ?? [] {
            guard let id = exercise["id"] as? String, let name = (exercise["name"] as? String)?.lowercased(),
                  defaultReps.contains(name) else { continue }
            add(id, Self.repPrefix + name)
        }
        for step in files["sleep.json"]?["steps"] as? [[String: Any]] ?? [] {
            guard let id = step["id"] as? String, let title = step["title"] as? String else { continue }
            add(id, Self.stepPrefix + title.lowercased())
        }
    }

    static func isCustom(_ exercise: [String: Any]) -> Bool { exercise["isCustom"] as? Bool ?? false }

    private mutating func add(_ id: String, _ alias: String) {
        // The first of two with the same name keeps the alias; the other syncs under its own ID.
        guard idByAlias[alias] == nil else { return }
        aliasByID[id] = alias
        idByAlias[alias] = id
    }

    /// Swaps every string (values and keys) that appears in `table`.
    static func translate(_ value: Any, using table: [String: String]) -> Any {
        switch value {
        case let string as String:
            return table[string] ?? string
        case let array as [Any]:
            return array.map { translate($0, using: table) }
        case let object as [String: Any]:
            return Dictionary(object.map { (table[$0.key] ?? $0.key, translate($0.value, using: table)) },
                              uniquingKeysWith: { first, _ in first })
        default:
            return value
        }
    }

    /// Gives a local ID to each rep counter exercise or wind-down step another phone has and this one
    /// doesn't. Returns false when the value names a built-in exercise this phone doesn't have, which
    /// only an app update can bring.
    mutating func prepare(for value: Any) -> Bool {
        switch value {
        case let string as String:
            guard idByAlias[string] == nil else { return true }
            if string.hasPrefix(Self.repPrefix) || string.hasPrefix(Self.stepPrefix) {
                add(UUID().uuidString, string)
            }
            return !string.hasPrefix(Self.builtInPrefix)
        case let array as [Any]:
            return array.allSatisfy { prepare(for: $0) }
        case let object as [String: Any]:
            return object.allSatisfy { prepare(for: $0.key) && prepare(for: $0.value) }
        default:
            return true
        }
    }
}

/// The data files as parsed JSON, read and changed one record at a time.
struct SyncDocuments {
    private(set) var files: [String: [String: Any]] = [:]
    private(set) var changed: Set<String> = []

    init(data: [String: Data]) throws {
        for (name, contents) in data where SyncSchema.files[name] != nil {
            guard let object = try? JSONSerialization.jsonObject(with: contents) as? [String: Any] else {
                throw SyncError.unreadable(file: name)
            }
            files[name] = object
        }
    }

    /// The changed files, encoded.
    func changedData() throws -> [String: Data] {
        try Dictionary(uniqueKeysWithValues: changed.map { name in
            (name, try JSONSerialization.data(withJSONObject: files[name] ?? [:], options: [.sortedKeys]))
        })
    }

    /// Every record on this phone: key → canonical JSON, with shared names in place of local IDs.
    func records(aliases: SyncAliases) throws -> [String: Data] {
        var records: [String: Data] = [:]
        func add(_ file: String, _ section: String, _ id: String, _ value: Any) throws {
            let key = SyncKey(file: file, section: section, id: aliases.aliasByID[id] ?? id)
            var shared = SyncAliases.translate(value, using: aliases.aliasByID)
            // The ticked wind-down steps are a set, saved in a different order every time.
            if section == "stepsDone", let ids = shared as? [String] { shared = ids.sorted() }
            records[key.string] = try Self.canonical(shared)
        }
        for (name, object) in files {
            guard let schema = SyncSchema.files[name] else { continue }
            for (path, shape) in schema.sections {
                let section = Self.value(at: path, in: object)
                switch shape {
                case .list(let idField):
                    for element in section as? [[String: Any]] ?? [] {
                        // Built-in exercises come with the app; only your own ones travel.
                        if name == "gym.json", path == "exercises", !SyncAliases.isCustom(element) { continue }
                        guard let id = element[idField] as? String else { continue }
                        try add(name, path, id, element)
                    }
                case .map:
                    for (id, value) in section as? [String: Any] ?? [:] {
                        try add(name, path, id, value)
                    }
                }
            }
            for (field, value) in object where schema.sections[field] == nil && !schema.local.contains(field) {
                let nested = schema.sections.keys.filter { $0.hasPrefix("\(field).") }
                var single = value
                if var dictionary = value as? [String: Any], !nested.isEmpty {
                    for path in nested { dictionary[String(path.dropFirst(field.count + 1))] = nil }
                    single = dictionary
                }
                try add(name, "", field, single)
            }
        }
        return records
    }

    /// Writes a record from another phone into the files; `nil` removes it.
    /// Returns false when it can't be used here, leaving the files as they were.
    @discardableResult
    mutating func apply(_ keyString: String, value data: Data?, aliases: inout SyncAliases) -> Bool {
        guard let key = SyncKey(keyString), let schema = SyncSchema.files[key.file] else { return false }
        var value: Any?
        if let data {
            guard let parsed = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
                  aliases.prepare(for: parsed) else { return false }
            value = SyncAliases.translate(parsed, using: aliases.idByAlias)
        }
        guard aliases.prepare(for: key.id) else { return false }
        let id = aliases.idByAlias[key.id] ?? key.id

        var object = files[key.file] ?? (try? JSONSerialization.jsonObject(with: Data(schema.empty.utf8)) as? [String: Any]) ?? [:]
        if key.section.isEmpty {
            guard !schema.local.contains(id) else { return false }
            // Keep the parts of this object that are synced record by record.
            if var new = value as? [String: Any], let old = object[id] as? [String: Any] {
                for path in schema.sections.keys where path.hasPrefix("\(id).") {
                    let child = String(path.dropFirst(id.count + 1))
                    new[child] = old[child]
                }
                value = new
            }
            object[id] = value
        } else {
            guard let shape = schema.sections[key.section] else { return false }
            var section = Self.value(at: key.section, in: object)
            switch shape {
            case .list(let idField):
                var list = section as? [[String: Any]] ?? []
                let index = list.firstIndex { $0[idField] as? String == id }
                if let element = value as? [String: Any] {
                    if let index { list[index] = element } else { list.append(element) }
                } else if let index {
                    list.remove(at: index)
                }
                section = list
            case .map:
                var map = section as? [String: Any] ?? [:]
                map[id] = value
                section = map
            }
            Self.set(section, at: key.section, in: &object)
        }
        files[key.file] = object
        changed.insert(key.file)
        return true
    }

    /// The same value always gives the same bytes.
    static func canonical(_ value: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .fragmentsAllowed])
    }

    private static func value(at path: String, in object: [String: Any]) -> Any? {
        let parts = path.split(separator: ".").map(String.init)
        guard let first = parts.first else { return nil }
        guard parts.count > 1 else { return object[first] }
        return (object[first] as? [String: Any])?[parts[1]]
    }

    private static func set(_ value: Any?, at path: String, in object: inout [String: Any]) {
        let parts = path.split(separator: ".").map(String.init)
        guard let first = parts.first else { return }
        guard parts.count > 1 else { object[first] = value; return }
        var parent = object[first] as? [String: Any] ?? [:]
        parent[parts[1]] = value
        object[first] = parent
    }
}
