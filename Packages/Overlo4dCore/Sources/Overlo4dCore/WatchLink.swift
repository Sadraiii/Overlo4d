import Foundation

/// What the iPhone and the Watch send each other. Plain values only, so the Watch needs none of the
/// phone's stores; exercises and plans are matched by ID.
public struct WatchSet: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    /// The phone's set type, carried through unchanged ("normal", "warmup", …).
    public var type: String
    public var weight: Double?
    public var reps: Int?
    public var seconds: Int?
    public var isDone: Bool
    public var assistance: Double?
    public var meters: Double?

    public init(id: UUID = UUID(), type: String = "normal", weight: Double? = nil, reps: Int? = nil,
                seconds: Int? = nil, isDone: Bool = false, assistance: Double? = nil, meters: Double? = nil) {
        self.id = id
        self.type = type
        self.weight = weight
        self.reps = reps
        self.seconds = seconds
        self.isDone = isDone
        self.assistance = assistance
        self.meters = meters
    }

    /// Weights in kg, distance in meters.
    public func value(of field: WatchField) -> Double? {
        switch field {
        case .weight: weight
        case .assistance: assistance
        case .reps: reps.map(Double.init)
        case .seconds: seconds.map(Double.init)
        case .meters: meters
        }
    }

    public mutating func set(_ field: WatchField, to value: Double) {
        let value = max(0, value)
        switch field {
        case .weight: weight = value
        case .assistance: assistance = value
        case .reps: reps = Int(value.rounded())
        case .seconds: seconds = Int(value.rounded())
        case .meters: meters = value
        }
    }
}

/// A number logged with a set.
public enum WatchField: String, Sendable, CaseIterable, Identifiable {
    case weight, assistance, reps, seconds, meters

    public var id: String { rawValue }
}

public struct WatchExercise: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var exerciseID: UUID
    public var name: String
    public var restSeconds: Int
    public var sets: [WatchSet]
    /// Says which numbers a set takes. Nil in workouts saved before the Watch knew it.
    public var kind: ExerciseKind?

    public init(id: UUID = UUID(), exerciseID: UUID, name: String, restSeconds: Int, sets: [WatchSet],
                kind: ExerciseKind? = nil) {
        self.id = id
        self.exerciseID = exerciseID
        self.name = name
        self.restSeconds = restSeconds
        self.sets = sets
        self.kind = kind
    }

    /// The numbers to show for `set`, whether or not it has them yet.
    public func fields(for set: WatchSet) -> [WatchField] {
        switch kind {
        case .weightReps, .weightedBodyweight: [.weight, .reps]
        case .assistedBodyweight: [.assistance, .reps]
        case .repsOnly: [.reps]
        case .duration: [.seconds]
        case .distanceDuration: [.meters, .seconds]
        case nil: WatchField.allCases.filter { set.value(of: $0) != nil }
        }
    }
}

public struct WatchPlan: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var exercises: [WatchExercise]

    public init(id: UUID, name: String, exercises: [WatchExercise]) {
        self.id = id
        self.name = name
        self.exercises = exercises
    }
}

/// Everything the Watch needs, replaced whole each time the phone sends it.
public struct WatchState: Codable, Sendable, Equatable {
    public var plans: [WatchPlan]
    public var upNextID: UUID?
    /// "kg" or "lb"; weights are always sent in kg.
    public var unit: String

    public init(plans: [WatchPlan] = [], upNextID: UUID? = nil, unit: String = "kg") {
        self.plans = plans
        self.upNextID = upNextID
        self.unit = unit
    }

    /// "Up next" first, then the phone's order.
    public var orderedPlans: [WatchPlan] {
        plans.filter { $0.id == upNextID } + plans.filter { $0.id != upNextID }
    }
}

/// A workout done on the Watch. Sent to the phone when finished.
public struct WatchSession: Codable, Sendable, Equatable, Identifiable {
    /// Also the finished workout's ID on the phone, so receiving it twice adds it once.
    public var id: UUID
    public var planID: UUID
    public var name: String
    public var startedAt: Date
    public var endedAt: Date?
    public var exercises: [WatchExercise]
    /// The workout the Watch saved to Apple Health, so the phone doesn't save it again.
    public var healthID: UUID?

    public init(plan: WatchPlan, startedAt: Date, id: UUID = UUID()) {
        self.id = id
        planID = plan.id
        name = plan.name
        self.startedAt = startedAt
        exercises = plan.exercises.map { exercise in
            var exercise = exercise
            exercise.sets = exercise.sets.map { set in
                var set = set
                set.id = UUID()
                set.isDone = false
                return set
            }
            return exercise
        }
    }

    public var setsDone: Int { exercises.reduce(0) { $0 + $1.sets.count { $0.isDone } } }
    public var setsTotal: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    /// The first set not yet done, in order.
    public var next: (exercise: Int, set: Int)? {
        for (index, exercise) in exercises.enumerated() {
            if let set = exercise.sets.firstIndex(where: { !$0.isDone }) { return (index, set) }
        }
        return nil
    }

    /// Ticks the next set and returns the rest to take after it, or nil when that was the last one.
    public mutating func tickNext() -> Int? {
        guard let next else { return nil }
        exercises[next.exercise].sets[next.set].isDone = true
        return self.next == nil ? nil : exercises[next.exercise].restSeconds
    }

    /// Takes back the most recent tick.
    public mutating func undoLast() {
        for exercise in exercises.indices.reversed() {
            if let set = exercises[exercise].sets.lastIndex(where: \.isDone) {
                exercises[exercise].sets[set].isDone = false
                return
            }
        }
    }

    /// Changes one of the next set's numbers, and the same one on later sets that had the same value.
    public mutating func adjustNext(_ field: WatchField, to value: Double) {
        guard let next else { return }
        let current = exercises[next.exercise].sets[next.set].value(of: field)
        for index in exercises[next.exercise].sets.indices where index >= next.set {
            if exercises[next.exercise].sets[index].value(of: field) == current {
                exercises[next.exercise].sets[index].set(field, to: value)
            }
        }
    }
}

/// How the values above travel over WatchConnectivity, which only takes property lists.
public enum WatchMessage {
    private static let stateKey = "state"
    private static let sessionKey = "session"

    public static func encode(_ state: WatchState) -> [String: Any] { wrap(state, stateKey) }
    public static func encode(_ session: WatchSession) -> [String: Any] { wrap(session, sessionKey) }
    public static func state(from message: [String: Any]) -> WatchState? { unwrap(message, stateKey) }
    public static func session(from message: [String: Any]) -> WatchSession? { unwrap(message, sessionKey) }

    private static func wrap(_ value: some Encodable, _ key: String) -> [String: Any] {
        (try? JSONEncoder().encode(value)).map { [key: $0] } ?? [:]
    }

    private static func unwrap<Value: Decodable>(_ message: [String: Any], _ key: String) -> Value? {
        (message[key] as? Data).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}
