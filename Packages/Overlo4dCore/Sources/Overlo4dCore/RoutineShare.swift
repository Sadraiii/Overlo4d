import Foundation

/// Plans or a strength program sent to someone else, as a file or a QR code. It carries the
/// exercises it uses, because `ExerciseDef.id` differs between phones.
public struct SharedRoutine: Codable, Sendable, Equatable {
    public var format: String
    public var version: Int
    public var plans: [Plan]
    public var program: StrengthProgram?
    /// Every exercise `plans` and `program` refer to.
    public var exercises: [ExerciseDef]
}

public enum RoutineShareError: Error, Equatable {
    case notARoutine
    case newerVersion
    case empty
}

/// The result of adding a shared routine to this phone's library.
public struct ImportedRoutine: Sendable, Equatable {
    public var plans: [Plan]
    public var program: StrengthProgram?
    /// Exercises this phone didn't have, to be added as custom ones.
    public var newExercises: [ExerciseDef]
}

public enum RoutineShare {
    static let format = "overlo4d.routine"
    static let version = 1
    /// A routine is a few kilobytes; anything far bigger is not one.
    public static let maximumBytes = 1_000_000

    private static let maximumPlans = 50
    private static let maximumExercisesPerDay = 60
    private static let maximumSets = 50
    private static let maximumWeeks = 104
    private static let maximumDays = 14
    private static let maximumText = 500

    // MARK: Export

    /// - Parameter includesLoads: also send target weights, training maxes and notes. Off, the
    ///   receiver sees only exercises, sets and reps.
    public static func export(
        plans: [Plan] = [], program: StrengthProgram? = nil, library: [ExerciseDef], includesLoads: Bool
    ) -> SharedRoutine {
        let cleanedPlans = plans.map { plan in
            var copy = plan
            copy.exercises = plan.exercises.map { exercise in
                var copy = exercise
                copy.sets = exercise.sets.map { set in
                    var copy = set
                    copy.isDone = false
                    copy.rpe = nil
                    if !includesLoads {
                        copy.weight = nil
                        copy.assistance = nil
                    }
                    return copy
                }
                if !includesLoads { copy.notes = "" }
                return copy
            }
            return copy
        }

        var cleanedProgram = program
        cleanedProgram?.endedAt = nil
        if !includesLoads {
            cleanedProgram?.lifts = program?.lifts.map { lift in
                var copy = lift
                copy.trainingMax = 0
                return copy
            } ?? []
            cleanedProgram?.days = program?.days.map { day in
                var copy = day
                copy.accessories = day.accessories.map { accessory in
                    var copy = accessory
                    copy.notes = ""
                    return copy
                }
                return copy
            } ?? []
        }

        let usedIDs = Set(plans.flatMap(\.exercises).map(\.exerciseID))
        let usedNames = Set((program.map(exerciseNames) ?? []).map { $0.lowercased() })
        let exercises = library.filter { usedIDs.contains($0.id) || usedNames.contains($0.name.lowercased()) }
        return SharedRoutine(format: format, version: version, plans: cleanedPlans, program: cleanedProgram, exercises: exercises)
    }

    public static func encode(_ routine: SharedRoutine) throws -> Data {
        let encoder = JSONEncoder()
        // Stable output, and shorter for a QR code.
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(routine)
    }

    // MARK: Import

    /// Reads a routine someone else made, so nothing in it is trusted.
    public static func decode(_ data: Data) throws -> SharedRoutine {
        struct Header: Decodable {
            let format: String
            let version: Int
        }
        guard data.count <= maximumBytes, let header = try? JSONDecoder().decode(Header.self, from: data),
              header.format == format else { throw RoutineShareError.notARoutine }
        guard header.version <= version else { throw RoutineShareError.newerVersion }
        guard let routine = try? JSONDecoder().decode(SharedRoutine.self, from: data) else { throw RoutineShareError.notARoutine }
        guard routine.plans.count <= maximumPlans else { throw RoutineShareError.notARoutine }
        let hasPlan = routine.plans.contains { !$0.exercises.isEmpty }
        let hasProgram = routine.program.map { isUsable($0) } ?? false
        guard hasPlan || hasProgram, routine.program == nil || hasProgram else { throw RoutineShareError.empty }
        return routine
    }

    private static func isUsable(_ program: StrengthProgram) -> Bool {
        (1...maximumWeeks).contains(program.weeks.count) && (1...maximumDays).contains(program.days.count)
            && program.lifts.count <= maximumExercisesPerDay
            && program.days.allSatisfy { $0.lifts.count <= maximumExercisesPerDay && $0.accessories.count <= maximumExercisesPerDay }
            && program.weeks.allSatisfy { $0.sets.count <= maximumSets }
    }

    /// Maps the routine onto this phone's exercises: by library key, then by name. Everything gets
    /// new IDs, so importing twice makes two copies and never overwrites anything.
    /// - Parameter trainingMax: this phone's training max for an exercise, used when the sender
    ///   left theirs out.
    public static func adapt(
        _ routine: SharedRoutine, to library: [ExerciseDef], startDate: Date, trainingMax: (ExerciseDef) -> Double?
    ) -> ImportedRoutine {
        var localByShared: [UUID: ExerciseDef] = [:]
        var localByName: [String: ExerciseDef] = [:]
        var added: [ExerciseDef] = []
        for shared in routine.exercises {
            let name = shared.name.lowercased()
            let local = library.first { shared.libraryKey != nil && $0.libraryKey == shared.libraryKey }
                ?? library.first { $0.name.lowercased() == name }
                ?? added.first { $0.name.lowercased() == name }
                ?? {
                    var copy = shared
                    copy.id = UUID()
                    copy.name = text(shared.name)
                    copy.isCustom = true
                    copy.libraryKey = nil
                    added.append(copy)
                    return copy
                }()
            localByShared[shared.id] = local
            localByName[name] = local
        }

        let plans = routine.plans.compactMap { plan -> Plan? in
            var supersets: [UUID: UUID] = [:]
            let exercises = plan.exercises.prefix(maximumExercisesPerDay).compactMap { exercise -> WorkoutExercise? in
                guard let local = localByShared[exercise.exerciseID] else { return nil }
                let superset = exercise.supersetID.map { id in
                    let new = supersets[id] ?? UUID()
                    supersets[id] = new
                    return new
                }
                return WorkoutExercise(
                    exerciseID: local.id, sets: exercise.sets.prefix(maximumSets).map(clean),
                    restSeconds: exercise.restSeconds.clamped(to: 0...3600), notes: text(exercise.notes),
                    supersetID: superset, repRange: exercise.repRange
                )
            }
            return exercises.isEmpty ? nil : Plan(name: text(plan.name), exercises: exercises)
        }

        var program = routine.program
        if var copy = program {
            let localName = { (name: String) in localByName[name.lowercased()]?.name ?? text(name) }
            copy.id = UUID()
            copy.name = text(copy.name)
            copy.summary = text(copy.summary)
            copy.rules = copy.rules.prefix(maximumDays).map(text)
            copy.startDate = startDate
            copy.endedAt = nil
            copy.lifts = copy.lifts.map { lift in
                let own = localByName[lift.exercise.lowercased()].flatMap(trainingMax)
                let sent = lift.trainingMax.clamped(to: 0...maximumKg)
                return .init(
                    exercise: localName(lift.exercise),
                    trainingMax: sent > 0 ? sent : own ?? emptyBarKg,
                    increment: lift.increment.clamped(to: 0...10)
                )
            }
            copy.days = copy.days.map { day in
                .init(
                    name: text(day.name), lifts: day.lifts.map(localName),
                    accessories: day.accessories.map {
                        .init(exercise: localName($0.exercise), sets: $0.sets.clamped(to: 1...maximumSets),
                              reps: $0.reps.clamped(to: 0...1000), notes: text($0.notes))
                    }
                )
            }
            copy.weeks = copy.weeks.map { week in
                var week = week
                week.phase = text(week.phase)
                week.note = text(week.note)
                week.sets = week.sets.map {
                    .init($0.percent.clamped(to: 0...150), $0.reps.clamped(to: 0...1000), amrap: $0.amrap, warmup: $0.warmup)
                }
                return week
            }
            program = copy
        }
        return ImportedRoutine(plans: plans, program: program, newExercises: added)
    }

    private static let maximumKg = 1000.0
    private static let emptyBarKg = 20.0

    private static func clean(_ set: WorkoutSet) -> WorkoutSet {
        var copy = set
        copy.id = UUID()
        copy.isDone = false
        copy.rpe = nil
        copy.weight = set.weight.map { $0.clamped(to: 0...maximumKg) }
        copy.assistance = set.assistance.map { $0.clamped(to: 0...maximumKg) }
        copy.reps = set.reps.map { $0.clamped(to: 0...1000) }
        copy.seconds = set.seconds.map { $0.clamped(to: 0...86_400) }
        copy.meters = set.meters.map { $0.clamped(to: 0...1_000_000) }
        return copy
    }

    private static func exerciseNames(_ program: StrengthProgram) -> [String] {
        program.lifts.map(\.exercise) + program.days.flatMap { $0.lifts + $0.accessories.map(\.exercise) }
    }

    private static func text(_ string: String) -> String {
        String(string.prefix(maximumText))
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
