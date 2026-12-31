import Foundation

/// Muscles drawn on the anatomy figure.
public enum Muscle: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest, frontDelts, sideDelts, rearDelts, biceps, triceps, forearms, abs, obliques
    case traps, upperBack, lats, lowerBack, glutes, quads, hamstrings, adductors, calves

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .chest: "Chest"
        case .frontDelts: "Front delts"
        case .sideDelts: "Side delts"
        case .rearDelts: "Rear delts"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .forearms: "Forearms"
        case .abs: "Abs"
        case .obliques: "Obliques"
        case .traps: "Traps"
        case .upperBack: "Upper back"
        case .lats: "Lats"
        case .lowerBack: "Lower back"
        case .glutes: "Glutes"
        case .quads: "Quads"
        case .hamstrings: "Hamstrings"
        case .adductors: "Adductors"
        case .calves: "Calves"
        }
    }

    /// The group a custom exercise is filed under when this is its first primary muscle.
    public var group: MuscleGroup {
        switch self {
        case .chest: .chest
        case .frontDelts, .sideDelts, .rearDelts: .shoulders
        case .biceps, .forearms: .biceps
        case .triceps: .triceps
        case .abs, .obliques: .core
        case .traps, .upperBack, .lats, .lowerBack: .back
        case .glutes: .glutes
        case .quads, .hamstrings, .adductors, .calves: .legs
        }
    }
}

public enum Equipment: String, Codable, CaseIterable, Identifiable, Sendable {
    case barbell, dumbbell, machine, cable, smith, ezBar, kettlebell, band, bodyweight, other

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .barbell: "Barbell"
        case .dumbbell: "Dumbbell"
        case .machine: "Machine"
        case .cable: "Cable"
        case .smith: "Smith machine"
        case .ezBar: "EZ bar"
        case .kettlebell: "Kettlebell"
        case .band: "Band"
        case .bodyweight: "Bodyweight"
        case .other: "Other"
        }
    }
}

public enum Grip: String, Codable, CaseIterable, Identifiable, Sendable {
    case overhand, underhand, neutral

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .overhand: "Overhand"
        case .underhand: "Underhand"
        case .neutral: "Neutral"
        }
    }
}

/// Whether the working muscles push the load away, pull it in, or hold it still.
public enum Force: String, Codable, CaseIterable, Identifiable, Sendable {
    case push, pull, hold

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .push: "Push"
        case .pull: "Pull"
        case .hold: "Hold"
        }
    }

    public var symbol: String {
        switch self {
        case .push: "arrow.up.forward"
        case .pull: "arrow.down.backward"
        case .hold: "pause.fill"
        }
    }
}

extension MuscleGroup {
    /// Muscles assumed for exercises saved before muscles were tracked.
    public var defaultMuscles: [Muscle] {
        switch self {
        case .chest: [.chest]
        case .back: [.lats, .upperBack]
        case .shoulders: [.frontDelts, .sideDelts]
        case .biceps: [.biceps]
        case .triceps: [.triceps]
        case .legs: [.quads, .hamstrings]
        case .glutes: [.glutes]
        case .core: [.abs]
        case .cardio, .fullBody, .other: []
        }
    }
}
