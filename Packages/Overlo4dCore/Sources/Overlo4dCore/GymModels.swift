import Foundation

public enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest, back, shoulders, biceps, triceps, legs, glutes, core, cardio, fullBody, other

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .chest: "Chest"
        case .back: "Back"
        case .shoulders: "Shoulders"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .legs: "Legs"
        case .glutes: "Glutes"
        case .core: "Core"
        case .cardio: "Cardio"
        case .fullBody: "Full Body"
        case .other: "Other"
        }
    }
}

public enum ExerciseKind: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Weight (kg) × reps, e.g. bench press.
    case weightReps
    /// Reps only, e.g. push-ups.
    case repsOnly
    /// Time only, e.g. plank.
    case duration
    /// Added weight × reps, e.g. weighted pull-ups.
    case weightedBodyweight
    /// Assistance × reps, e.g. machine-assisted pull-ups. Less assistance is better.
    case assistedBodyweight
    /// Distance and time, e.g. running.
    case distanceDuration

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .weightReps: "Weight & Reps"
        case .repsOnly: "Reps Only"
        case .duration: "Duration"
        case .weightedBodyweight: "Weighted Bodyweight"
        case .assistedBodyweight: "Assisted Bodyweight"
        case .distanceDuration: "Distance & Time"
        }
    }
}

public struct ExerciseDef: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var name: String
    public var muscle: MuscleGroup
    public var kind: ExerciseKind
    public var isCustom = false
    // Optional so data saved before these existed still decodes; filled from the library on load.
    public var equipment: Equipment?
    public var primaryMuscles: [Muscle]?
    public var secondaryMuscles: [Muscle]?
    /// Stabilisers: worked a little, not counted towards weekly sets.
    public var tertiaryMuscles: [Muscle]?
    public var grip: Grip?
    public var force: Force?
    /// The fixed identity of a built-in exercise, the same on every phone (`id` differs per install).
    /// Nil for custom exercises.
    public var libraryKey: String?

    public init(
        id: UUID = UUID(), name: String, muscle: MuscleGroup, kind: ExerciseKind, isCustom: Bool = false,
        equipment: Equipment? = nil, primaryMuscles: [Muscle]? = nil, secondaryMuscles: [Muscle]? = nil,
        tertiaryMuscles: [Muscle]? = nil, grip: Grip? = nil, force: Force? = nil, libraryKey: String? = nil
    ) {
        self.id = id
        self.name = name
        self.muscle = muscle
        self.kind = kind
        self.isCustom = isCustom
        self.equipment = equipment
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.tertiaryMuscles = tertiaryMuscles
        self.grip = grip
        self.force = force
        self.libraryKey = libraryKey
    }

    public var primary: [Muscle] { primaryMuscles ?? muscle.defaultMuscles }
    public var secondary: [Muscle] { secondaryMuscles ?? [] }
    public var tertiary: [Muscle] { tertiaryMuscles ?? [] }

    /// Primary muscles, e.g. "Quads, Glutes", or the group when none are set.
    public var muscleSummary: String {
        primary.isEmpty ? muscle.label : primary.map(\.label).joined(separator: ", ")
    }
}

public enum SetType: String, Codable, CaseIterable, Identifiable, Sendable {
    case normal, warmup, drop, failure

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .normal: "Normal"
        case .warmup: "Warm-up"
        case .drop: "Drop Set"
        case .failure: "Failure"
        }
    }

    /// Short badge shown instead of the set number (empty for normal sets).
    public var badge: String {
        switch self {
        case .normal: ""
        case .warmup: "W"
        case .drop: "D"
        case .failure: "F"
        }
    }
}

public struct WorkoutSet: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var type: SetType = .normal
    /// Kilograms.
    public var weight: Double?
    public var reps: Int?
    public var seconds: Int?
    /// Assistance in kg for assisted exercises. Kept apart from `weight` so it never counts as volume.
    public var assistance: Double?
    public var meters: Double?
    public var isDone = false
    /// How hard the set felt, as RPE (6–10, 10 = nothing left). Optional.
    public var rpe: Double?

    public init(
        id: UUID = UUID(), type: SetType = .normal, weight: Double? = nil, reps: Int? = nil, seconds: Int? = nil,
        assistance: Double? = nil, meters: Double? = nil, isDone: Bool = false, rpe: Double? = nil
    ) {
        self.id = id
        self.type = type
        self.weight = weight
        self.reps = reps
        self.seconds = seconds
        self.assistance = assistance
        self.meters = meters
        self.isDone = isDone
        self.rpe = rpe
    }

    /// A fresh, not-done copy (new ID) used when adding sets or starting from a plan.
    public func copyForNewSet() -> WorkoutSet {
        WorkoutSet(type: type, weight: weight, reps: reps, seconds: seconds, assistance: assistance, meters: meters)
    }

    public var volume: Double { (weight ?? 0) * Double(reps ?? 0) }

    /// Estimated one-rep max (Epley formula).
    public var estimatedOneRepMax: Double {
        guard let weight, let reps, reps > 0, weight > 0 else { return 0 }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }

    public var hasValues: Bool { weight != nil || reps != nil || seconds != nil || assistance != nil || meters != nil }
}

public struct WorkoutExercise: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var exerciseID: UUID
    public var sets: [WorkoutSet]
    /// Rest timer after completing a set; 0 = off.
    public var restSeconds = 90
    public var notes = ""
    /// Neighbouring exercises with the same ID form a superset.
    public var supersetID: UUID?
    /// Reps to climb through before adding weight; nil keeps the planned reps.
    public var repRange: Progression.RepRange?

    public init(
        id: UUID = UUID(), exerciseID: UUID, sets: [WorkoutSet], restSeconds: Int = 90, notes: String = "",
        supersetID: UUID? = nil, repRange: Progression.RepRange? = nil
    ) {
        self.id = id
        self.exerciseID = exerciseID
        self.sets = sets
        self.restSeconds = restSeconds
        self.notes = notes
        self.supersetID = supersetID
        self.repRange = repRange
    }
}

public struct Workout: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var name: String
    public var startedAt: Date
    public var endedAt: Date?
    public var exercises: [WorkoutExercise]
    public var notes = ""
    /// The plan this workout was started from, if any.
    public var planID: UUID?
    /// The Apple Health workout (e.g. from Apple Watch) this session was merged with.
    public var linkedHealthID: UUID?
    /// The workout Overlo4d itself saved to Apple Health for this session.
    public var savedHealthID: UUID?
    /// The strength-program day this workout was started from, if any.
    public var programDay: ProgramDayRef?
    /// Set once the date, start, end or duration was changed by hand.
    public var timesEdited: Bool?

    public init(
        id: UUID = UUID(), name: String, startedAt: Date, endedAt: Date? = nil, exercises: [WorkoutExercise],
        notes: String = "", planID: UUID? = nil, linkedHealthID: UUID? = nil, savedHealthID: UUID? = nil,
        programDay: ProgramDayRef? = nil, timesEdited: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.exercises = exercises
        self.notes = notes
        self.planID = planID
        self.linkedHealthID = linkedHealthID
        self.savedHealthID = savedHealthID
        self.programDay = programDay
        self.timesEdited = timesEdited
    }

    public var duration: TimeInterval { (endedAt ?? .now).timeIntervalSince(startedAt) }
    public var allSets: [WorkoutSet] { exercises.flatMap(\.sets) }
    public var completedSets: [WorkoutSet] { allSets.filter(\.isDone) }
    public var volume: Double { completedSets.reduce(0) { $0 + $1.volume } }
}

public struct Plan: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var name: String
    /// Template exercises; set weights/reps are the targets.
    public var exercises: [WorkoutExercise]

    public init(id: UUID = UUID(), name: String, exercises: [WorkoutExercise]) {
        self.id = id
        self.name = name
        self.exercises = exercises
    }
}

public struct GymData: Codable, Sendable {
    public var exercises: [ExerciseDef] = []
    public var workouts: [Workout] = []
    public var plans: [Plan] = []
    /// The workout currently in progress, kept on disk so it survives the app being closed.
    public var activeWorkout: Workout?
    /// Notes pinned to an exercise (seat height, grip cues…), shown every time it's done.
    public var exerciseNotes: [String: String]?
    /// Cardio logged by hand (runs, rides…), apart from lifting workouts.
    public var cardio: [CardioSession]?
    /// Weights to work up to, one per exercise.
    public var liftGoals: [LiftGoal]?
    /// Weekly sets to aim for, by muscle.
    public var muscleTargets: [String: Int]?

    public init(
        exercises: [ExerciseDef] = [], workouts: [Workout] = [], plans: [Plan] = [], activeWorkout: Workout? = nil,
        exerciseNotes: [String: String]? = nil, cardio: [CardioSession]? = nil, liftGoals: [LiftGoal]? = nil,
        muscleTargets: [String: Int]? = nil
    ) {
        self.exercises = exercises
        self.workouts = workouts
        self.plans = plans
        self.activeWorkout = activeWorkout
        self.exerciseNotes = exerciseNotes
        self.cardio = cardio
        self.liftGoals = liftGoals
        self.muscleTargets = muscleTargets
    }

    // Plans were called routines in earlier versions; keep the stored key.
    enum CodingKeys: String, CodingKey {
        case exercises, workouts, activeWorkout, exerciseNotes, cardio, liftGoals, muscleTargets
        case plans = "routines"
    }
}

public enum RecordKind: String, CaseIterable, Sendable {
    case heaviestWeight, bestOneRepMax, bestSetVolume, mostReps, longestDuration
    case leastAssistance, longestDistance, bestPace

    public var label: String {
        switch self {
        case .heaviestWeight: "Heaviest Weight"
        case .bestOneRepMax: "Best 1RM"
        case .bestSetVolume: "Best Set Volume"
        case .mostReps: "Most Reps"
        case .longestDuration: "Longest Time"
        case .leastAssistance: "Least Assistance"
        case .longestDistance: "Longest Distance"
        case .bestPace: "Best Pace"
        }
    }

    /// Less assistance and a lower pace (seconds per km) are better.
    public var lowerIsBetter: Bool { self == .leastAssistance || self == .bestPace }

    public static func kinds(for kind: ExerciseKind) -> [RecordKind] {
        switch kind {
        case .weightReps: [.heaviestWeight, .bestOneRepMax, .bestSetVolume, .mostReps]
        case .repsOnly: [.mostReps]
        case .duration: [.longestDuration]
        case .weightedBodyweight: [.heaviestWeight, .mostReps]
        case .assistedBodyweight: [.leastAssistance, .mostReps]
        case .distanceDuration: [.longestDistance, .longestDuration, .bestPace]
        }
    }

    /// The set's value for this record, or nil when the set doesn't count for it.
    public func value(of set: WorkoutSet) -> Double? {
        let value: Double? = switch self {
        case .heaviestWeight: set.weight
        case .bestOneRepMax: set.estimatedOneRepMax
        case .bestSetVolume: set.volume
        case .mostReps: set.reps.map(Double.init)
        case .longestDuration: set.seconds.map(Double.init)
        case .longestDistance: set.meters
        case .leastAssistance: (set.reps ?? 0) > 0 ? set.assistance : nil
        case .bestPace: (set.meters ?? 0) >= 1000 ? Pace.secondsPerKm(meters: set.meters, seconds: set.seconds) : nil
        }
        guard let value else { return nil }
        // No assistance at all (0 kg) is the best possible; every other record needs a positive value.
        return self == .leastAssistance ? (value >= 0 ? value : nil) : (value > 0 ? value : nil)
    }

    public func isBetter(_ value: Double, than other: Double) -> Bool {
        lowerIsBetter ? value < other : value > other
    }
}

/// Which program day a workout was started from. Weeks and days are 0-based.
public struct ProgramDayRef: Codable, Hashable, Sendable {
    public var programID: UUID
    public var week: Int
    public var day: Int

    public init(programID: UUID, week: Int, day: Int) {
        self.programID = programID
        self.week = week
        self.day = day
    }
}
