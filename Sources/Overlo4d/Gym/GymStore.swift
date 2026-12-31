import Foundation
import Observation
import Overlo4dCore
import Overlo4dKit
import WidgetKit

/// One logged session of an exercise, used for history and charts.
struct ExerciseSession: Identifiable, Hashable {
    var id: UUID { workoutID }
    let workoutID: UUID
    let workoutName: String
    let date: Date
    let sets: [WorkoutSet]
}

@MainActor
@Observable
final class GymStore {
    private(set) var exercises: [ExerciseDef] {
        didSet { exerciseIndex = Self.index(of: exercises) }
    }
    /// Where each exercise sits in `exercises`: history and records look them up one by one, far too
    /// often to search a library of hundreds each time.
    @ObservationIgnored private var exerciseIndex: [UUID: Int] = [:]
    /// Finished workouts, newest first.
    private(set) var workouts: [Workout]
    private(set) var plans: [Plan]
    /// The workout in progress. The workout screen edits its own copy and pushes changes via `updateActive`.
    private(set) var activeWorkout: Workout?
    /// Bumped when something other than the workout screen changes `activeWorkout`.
    var externalEdits = 0
    /// The plan the just-finished workout came from, changed to match it. Nil when nothing differs.
    private(set) var planUpdate: Plan?
    /// Whether the workout screen is shown (vs. minimized to the bottom bar).
    var isPresentingWorkout = false
    /// The workout that was just finished, shown on the summary screen.
    private(set) var summaryWorkout: Workout?
    /// Set IDs that were personal records at the time, with the record kinds they set.
    private(set) var records: [UUID: [RecordKind]] = [:]
    /// Workouts from Apple Health not recorded by Overlo4d and not merged into an Overlo4d workout, newest first.
    private(set) var healthWorkouts: [HealthWorkout] = []
    /// Notes pinned to exercises, by exercise ID.
    private(set) var exerciseNotes: [UUID: String]
    /// Cardio sessions logged by hand, newest first.
    var cardio: [CardioSession]
    /// Weights to work up to, one per exercise.
    private(set) var liftGoals: [LiftGoal] = []
    /// Weekly sets to aim for, by muscle.
    private(set) var muscleTargets: [String: Int] = [:]
    /// A deload week chosen for a later day.
    var deloadPlanned: Date? {
        didSet { UserDefaults.standard.set(deloadPlanned?.timeIntervalSince1970 ?? 0, forKey: "deload.planned") }
    }
    /// When the running (or last) deload week was started by hand.
    var deloadStart: Date? {
        didSet { UserDefaults.standard.set(deloadStart?.timeIntervalSince1970 ?? 0, forKey: "deload.start") }
    }
    /// When a deload was ended early.
    var deloadEnd: Date? {
        didSet { UserDefaults.standard.set(deloadEnd?.timeIntervalSince1970 ?? 0, forKey: "deload.end") }
    }

    private let fileURL = URL.documentsDirectory.appending(path: "gym.json")
    /// The file couldn't be read at launch, so nothing is saved until the store is loaded again.
    @ObservationIgnored private(set) var isUnreadable = false
    /// A write waiting for typing to settle (see `saveSoon`).
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    init() {
        var data = GymData()
        switch StoreFile.load(GymData.self, from: fileURL) {
        case .value(let saved): data = saved
        case .empty: break
        case .unreadable: isUnreadable = true
        }
        // One copy from before 0.6 rewrites the file, in case the update has to be undone.
        StoreFile.backUpOnce(fileURL, to: URL.documentsDirectory.appending(path: "gym-before-0.6.json"))
        let library = ExerciseLibrary.merge(into: data.exercises)
        exercises = library
        exerciseIndex = Self.index(of: library)
        workouts = data.workouts.sorted { $0.startedAt > $1.startedAt }
        plans = data.plans
        activeWorkout = data.activeWorkout
        liftGoals = data.liftGoals ?? []
        muscleTargets = data.muscleTargets ?? [:]
        exerciseNotes = Dictionary(uniqueKeysWithValues: (data.exerciseNotes ?? [:]).compactMap { key, value in UUID(uuidString: key).map { ($0, value) } })
        cardio = (data.cardio ?? []).sorted { $0.start > $1.start }
        let deload = UserDefaults.standard.double(forKey: "deload.start")
        deloadStart = deload > 0 ? Date(timeIntervalSince1970: deload) : nil
        let planned = UserDefaults.standard.double(forKey: "deload.planned")
        deloadPlanned = planned > 0 ? Date(timeIntervalSince1970: planned) : nil
        let deloadStop = UserDefaults.standard.double(forKey: "deload.end")
        deloadEnd = deloadStop > 0 ? Date(timeIntervalSince1970: deloadStop) : nil
        let migrated = migrateAssistedSets()
        if exercises != data.exercises || migrated { save() }
        recomputeRecords()
        if !isUnreadable { writeSnapshot() }
        if let activeWorkout {
            LiveActivityManager.shared.resume(for: activeWorkout, exercises: exercise(_:))
        } else if !isUnreadable {
            LiveActivityManager.shared.endLeftovers()
        }
    }

    func save() {
        pendingSave?.cancel()
        pendingSave = nil
        guard !isUnreadable else { return }
        let data = GymData(exercises: exercises, workouts: workouts, plans: plans, activeWorkout: activeWorkout, exerciseNotes: exerciseNotes.isEmpty ? nil : Dictionary(uniqueKeysWithValues: exerciseNotes.map { ($0.key.uuidString, $0.value) }), cardio: cardio.isEmpty ? nil : cardio, liftGoals: liftGoals.isEmpty ? nil : liftGoals, muscleTargets: muscleTargets.isEmpty ? nil : muscleTargets)
        DataWriter.write(data, to: fileURL)
    }

    /// Saves shortly, so typing in a workout doesn't rewrite the whole log on every keystroke.
    /// `flush()` writes at once when the app leaves the foreground.
    func saveSoon() {
        guard pendingSave == nil else { return }
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    /// Writes a waiting save now.
    func flush() {
        if pendingSave != nil { save() }
    }

    /// Drops a waiting save, for when the file on disk has just been replaced by a restore.
    func cancelPendingSave() {
        pendingSave?.cancel()
        pendingSave = nil
    }

    // MARK: Exercises

    func exercise(_ id: UUID) -> ExerciseDef? {
        // Read `exercises` first, so views that look one up still update when it changes.
        let all = exercises
        return exerciseIndex[id].map { all[$0] }
    }

    private static func index(of exercises: [ExerciseDef]) -> [UUID: Int] {
        Dictionary(exercises.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func name(of id: UUID) -> String {
        exercise(id)?.name ?? "Deleted Exercise"
    }

    func addExercise(_ exercise: ExerciseDef) {
        exercises.append(exercise)
        save()
    }

    /// Sets of assisted exercises saved before 0.6 hold the assistance in `weight`. Moves it to
    /// `assistance` so it isn't counted as volume. Does nothing once moved. Returns whether anything changed.
    private func migrateAssistedSets() -> Bool {
        let assisted = Set(exercises.filter { $0.kind == .assistedBodyweight }.map(\.id))
        guard !assisted.isEmpty else { return false }
        var changed = false
        func fix(_ list: inout [WorkoutExercise]) {
            for e in list.indices where assisted.contains(list[e].exerciseID) {
                for s in list[e].sets.indices where list[e].sets[s].weight != nil && list[e].sets[s].assistance == nil {
                    list[e].sets[s].assistance = list[e].sets[s].weight
                    list[e].sets[s].weight = nil
                    changed = true
                }
            }
        }
        for w in workouts.indices { fix(&workouts[w].exercises) }
        for p in plans.indices { fix(&plans[p].exercises) }
        if activeWorkout != nil { fix(&activeWorkout!.exercises) }
        return changed
    }

    func updateExercise(_ exercise: ExerciseDef) {
        guard let index = exercises.firstIndex(where: { $0.id == exercise.id }) else { return }
        exercises[index] = exercise
        recomputeRecords()
        save()
    }

    /// The note pinned to an exercise, or "" when there is none.
    func pinnedNote(for exerciseID: UUID) -> String {
        exerciseNotes[exerciseID] ?? ""
    }

    func setPinnedNote(_ note: String, for exerciseID: UUID) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != pinnedNote(for: exerciseID) else { return }
        exerciseNotes[exerciseID] = trimmed.isEmpty ? nil : trimmed
        save()
    }

    func isUsed(_ exercise: ExerciseDef) -> Bool {
        let uses: ([WorkoutExercise]) -> Bool = { $0.contains { $0.exerciseID == exercise.id } }
        return workouts.contains { uses($0.exercises) }
            || plans.contains { uses($0.exercises) }
            || uses(activeWorkout?.exercises ?? [])
    }

    func deleteExercise(_ exercise: ExerciseDef) {
        exercises.removeAll { $0.id == exercise.id }
        liftGoals.removeAll { $0.exerciseID == exercise.id }
        save()
    }

    // MARK: Goals

    /// Replaces the weekly set targets; zero means no target.
    func setMuscleTargets(_ targets: [String: Int]) {
        muscleTargets = targets.filter { $0.value > 0 }
        save()
    }

    func liftGoal(for exerciseID: UUID) -> LiftGoal? {
        liftGoals.first { $0.exerciseID == exerciseID }
    }

    /// The heaviest weight lifted, warm-ups left out. 0 before the first set.
    func heaviestLift(for exerciseID: UUID) -> Double {
        sessions(for: exerciseID)
            .flatMap(\.sets)
            .filter { $0.type != .warmup && ($0.reps ?? 0) > 0 }
            .compactMap(\.weight)
            .max() ?? 0
    }

    func setLiftGoal(for exerciseID: UUID, targetKg: Double) {
        let start = liftGoal(for: exerciseID)?.startKg ?? heaviestLift(for: exerciseID)
        removeLiftGoal(for: exerciseID)
        liftGoals.append(LiftGoal(exerciseID: exerciseID, targetKg: targetKg, startKg: start))
        save()
    }

    func removeLiftGoal(for exerciseID: UUID) {
        liftGoals.removeAll { $0.exerciseID == exerciseID }
        save()
    }

    // MARK: Active workout

    func startEmptyWorkout() {
        guard activeWorkout == nil else { isPresentingWorkout = true; return }
        begin(Workout(name: defaultWorkoutName(), startedAt: .now, exercises: []))
    }

    func startWorkout(from plan: Plan) {
        start(name: plan.name, exercises: plan.exercises, planID: plan.id)
    }

    /// Starts a workout from template exercises (an empty list, a plan or a past workout).
    func start(name: String, exercises templates: [WorkoutExercise], restSeconds: Int? = nil, planID: UUID? = nil, programDay: ProgramDayRef? = nil) {
        guard activeWorkout == nil else { isPresentingWorkout = true; return }
        let exercises = templates.map { template in
            WorkoutExercise(
                exerciseID: template.exerciseID,
                // A program day already sets its own sets and loads, so a deload doesn't trim it.
                sets: (programDay == nil ? deloaded(template.sets) : template.sets).map { $0.copyForNewSet() },
                restSeconds: restSeconds ?? template.restSeconds,
                notes: template.notes,
                supersetID: template.supersetID,
                repRange: template.repRange
            )
        }
        .withRenewedSupersets()
        begin(Workout(name: name, startedAt: .now, exercises: exercises, planID: planID, programDay: programDay))
    }

    /// Rest timer used for exercises added to a workout (set on the start sheet).
    var defaultRestSeconds: Int {
        get { UserDefaults.standard.object(forKey: "defaultRestSeconds") as? Int ?? 90 }
        set { UserDefaults.standard.set(newValue, forKey: "defaultRestSeconds") }
    }

    private func begin(_ workout: Workout) {
        summaryWorkout = nil
        activeWorkout = workout
        isPresentingWorkout = true
        save()
        LiveActivityManager.shared.start(for: workout, exercises: exercise(_:))
    }

    /// Keeps the running workout and its Live Activity up to date. `rest` is a running rest
    /// countdown, `restPaused` the seconds left on a paused one.
    func updateActive(_ workout: Workout, rest: ClosedRange<Date>?, restPaused: TimeInterval? = nil) {
        guard let previous = activeWorkout else { return }
        if previous != workout {
            activeWorkout = workout
            // Ticking a set off is saved at once; typing waits a moment.
            if previous.completedSets.count != workout.completedSets.count || previous.exercises.count != workout.exercises.count {
                save()
            } else {
                saveSoon()
            }
        }
        if previous.startedAt != workout.startedAt {
            // The lock screen timer counts from the start, which a Live Activity can't change.
            LiveActivityManager.shared.start(for: workout, exercises: exercise(_:))
        }
        LiveActivityManager.shared.update(for: workout, rest: rest, restPaused: restPaused, exercises: exercise(_:))
    }

    /// Starts or ends the running workout's Live Activity after the setting was switched.
    func liveActivitySettingChanged() {
        if let activeWorkout, LiveActivityManager.isEnabled {
            LiveActivityManager.shared.start(for: activeWorkout, exercises: exercise(_:))
        } else {
            LiveActivityManager.shared.end()
        }
    }

    func newWorkoutExercise(for exercise: ExerciseDef) -> WorkoutExercise {
        // Same sets and set types as last time (values come from the "Previous" column).
        let previous = previousSets(for: exercise.id)
        let sets = previous.isEmpty ? [WorkoutSet()] : previous.map { WorkoutSet(type: $0.type) }
        let timed = exercise.kind == .duration || exercise.kind == .distanceDuration
        return WorkoutExercise(exerciseID: exercise.id, sets: sets, restSeconds: timed ? 60 : defaultRestSeconds)
    }

    /// Saves the workout to history, keeping only completed sets. Returns false if nothing was completed.
    func finishWorkout(_ draft: Workout) -> Bool {
        var workout = draft
        // An end time set during the workout is kept, unless it is still to come.
        workout.endedAt = max(workout.startedAt, min(draft.endedAt ?? .now, .now))
        workout.exercises = workout.exercises.compactMap { exercise in
            var exercise = exercise
            exercise.sets = exercise.sets.filter { $0.isDone && $0.hasValues }
            return exercise.sets.isEmpty ? nil : exercise
        }
        guard !workout.exercises.isEmpty else { return false }
        workouts.insert(workout, at: 0)
        // The start may have been moved to an earlier day, so keep history newest first.
        workouts.sort { $0.startedAt > $1.startedAt }
        activeWorkout = nil
        summaryWorkout = workout
        // A lightened deload session isn't what the plan should ask for next time.
        planUpdate = isDeloadSession(workout) ? nil : plans.first { $0.id == draft.planID }?.updated(toMatch: draft)
        recomputeRecords()
        save()
        writeSnapshot()
        LiveActivityManager.shared.finish(workout, exercises: exercise(_:))
        return true
    }

    func discardActiveWorkout() {
        activeWorkout = nil
        isPresentingWorkout = false
        save()
        LiveActivityManager.shared.end()
    }

    func closeSummary() {
        isPresentingWorkout = false
        summaryWorkout = nil
    }

    func defaultWorkoutName() -> String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Morning Workout"
        case 12..<17: "Afternoon Workout"
        case 17..<22: "Evening Workout"
        default: "Night Workout"
        }
    }

    // MARK: History

    func workout(_ id: UUID) -> Workout? {
        workouts.first { $0.id == id }
    }

    func deleteWorkout(_ workout: Workout) {
        workouts.removeAll { $0.id == workout.id }
        recomputeRecords()
        save()
        writeSnapshot()
    }

    /// Puts a deleted workout back (Undo in History).
    func restoreWorkout(_ workout: Workout) {
        guard !workouts.contains(where: { $0.id == workout.id }) else { return }
        workouts.append(workout)
        workouts.sort { $0.startedAt > $1.startedAt }
        recomputeRecords()
        save()
        writeSnapshot()
    }

    /// Saves an edited workout, or adds one logged afterwards from History.
    func updateWorkout(_ workout: Workout) {
        if let index = workouts.firstIndex(where: { $0.id == workout.id }) {
            workouts[index] = workout
        } else {
            workouts.append(workout)
        }
        workouts.sort { $0.startedAt > $1.startedAt }
        recomputeRecords()
        save()
        writeSnapshot()
    }

    /// Finished workouts done from a plan, newest first. Workouts from before plans were linked are matched by name.
    func sessions(of plan: Plan) -> [Workout] {
        workouts.filter { $0.planID == plan.id || ($0.planID == nil && $0.name == plan.name) }
    }

    /// When the exercise was last done, with its sets.
    func lastSession(for exerciseID: UUID) -> ExerciseSession? {
        sessions(for: exerciseID).first
    }

    /// Whether the workout screen suggests what to load next (Settings › Progression).
    var showsProgression: Bool { UserDefaults.standard.object(forKey: "progression.enabled") as? Bool ?? true }

    /// The jump used when a suggestion goes heavier: the Settings choice, or by equipment when automatic (0).
    func progressionStep(for exerciseID: UUID, weight: Double) -> Double {
        let chosen = UserDefaults.standard.double(forKey: "progression.step")
        if chosen > 0 { return chosen }
        return Progression.step(equipment: exercise(exerciseID)?.equipment?.rawValue, weight: weight, unit: Units.weight)
    }

    /// What to load next time, from the last sessions of the exercise: more weight once every set
    /// reached `targetReps`, the same weight while reps are missing, lighter after a plateau.
    func progression(for exerciseID: UUID, targetReps: Int?, range: Progression.RepRange? = nil) -> Progression.Suggestion? {
        var history: [[Progression.PastSet]] = []
        for workout in workouts where !isDeloadSession(workout) {
            let sets = workout.exercises.filter { $0.exerciseID == exerciseID }.flatMap(\.sets)
                .filter { $0.type == .normal && ($0.weight ?? 0) > 0 && ($0.reps ?? 0) > 0 }
                .map { Progression.PastSet(weight: $0.weight ?? 0, reps: $0.reps ?? 0, rpe: $0.rpe) }
            if !sets.isEmpty { history.append(sets) }
            if history.count == 3 { break }
        }
        guard let top = history.first?.map(\.weight).max() else { return nil }
        let step = progressionStep(for: exerciseID, weight: top)
        if isDeloading {
            // During a deload week the suggestion is lighter on purpose, whatever last time looked like.
            guard let reps = range?.low ?? targetReps ?? history.first?.first?.reps, reps > 0 else { return nil }
            return Progression.Suggestion(
                weight: Deload.weight(top, step: step), reps: reps, action: .deload,
                reason: "Deload week: about 10% lighter, and stop well short of failure."
            )
        }
        return Progression.suggest(sessions: history, targetReps: targetReps, range: range, step: step, unit: Units.weight)
    }

    /// Weight to try next time, for callers that only need the number.
    func suggestedWeight(for exerciseID: UUID, targetReps: Int?) -> (weight: Double, increase: Bool)? {
        progression(for: exerciseID, targetReps: targetReps).map { ($0.weight, $0.action == .increase) }
    }

    /// Last time's set to show beside each of today's sets: warm-ups pair with warm-ups and working
    /// sets with working sets, so an extra warm-up doesn't shift the whole column.
    func previousMatches(for exercise: WorkoutExercise) -> [WorkoutSet?] {
        let previous = previousSets(for: exercise.exerciseID)
        guard !previous.isEmpty else { return exercise.sets.map { _ in nil } }
        return PreviousSets.match(current: exercise.sets.map { $0.type == .warmup }, previous: previous.map { $0.type == .warmup })
            .map { $0.map { previous[$0] } }
    }

    /// Completed sets from the most recent finished workout containing the exercise.
    func previousSets(for exerciseID: UUID) -> [WorkoutSet] {
        for workout in workouts {
            if let exercise = workout.exercises.first(where: { $0.exerciseID == exerciseID }) {
                return exercise.sets
            }
        }
        return []
    }

    /// All sessions of an exercise, newest first.
    func sessions(for exerciseID: UUID) -> [ExerciseSession] {
        workouts.compactMap { workout in
            let sets = workout.exercises.filter { $0.exerciseID == exerciseID }.flatMap(\.sets)
            guard !sets.isEmpty else { return nil }
            return ExerciseSession(workoutID: workout.id, workoutName: workout.name, date: workout.startedAt, sets: sets)
        }
    }

    /// Best value ever for each record kind of an exercise, with the date it was set.
    func bests(for exercise: ExerciseDef) -> [(kind: RecordKind, value: Double, date: Date)] {
        let sessions = sessions(for: exercise.id)
        return RecordKind.kinds(for: exercise.kind).compactMap { kind in
            var best: (value: Double, date: Date)?
            for session in sessions {
                for set in session.sets where set.type != .warmup {
                    guard let value = kind.value(of: set) else { continue }
                    if best.map({ kind.isBetter(value, than: $0.value) }) ?? true { best = (value, session.date) }
                }
            }
            return best.map { (kind, $0.value, $0.date) }
        }
    }

    func recordCount(in workout: Workout) -> Int {
        workout.allSets.reduce(0) { $0 + (records[$1.id] == nil ? 0 : 1) }
    }

    /// Walks history oldest → newest and marks the best set of each session that beats all earlier sessions.
    /// The very first session of an exercise doesn't count as a record.
    private func recomputeRecords() {
        var bests: [UUID: [RecordKind: Double]] = [:]
        var result: [UUID: [RecordKind]] = [:]
        for workout in workouts.reversed() {
            // An exercise listed twice counts once, against the bests from before this workout.
            let entries = Dictionary(grouping: workout.exercises, by: \.exerciseID)
            var seen = Set<UUID>()
            for id in workout.exercises.map(\.exerciseID) where seen.insert(id).inserted {
                guard let def = self.exercise(id) else { continue }
                let previous = bests[id]
                let workingSets = (entries[id] ?? []).flatMap(\.sets).filter { $0.type != .warmup }
                for kind in RecordKind.kinds(for: def.kind) {
                    let scored = workingSets.compactMap { set in kind.value(of: set).map { (set: set, value: $0) } }
                    guard let best = scored.max(by: { kind.isBetter($1.value, than: $0.value) }) else { continue }
                    let earlier = previous?[kind]
                    let beatsEarlier = earlier.map { kind.isBetter(best.value, than: $0) } ?? true
                    // The first session of an exercise doesn't count as a record.
                    if previous != nil && beatsEarlier {
                        result[best.set.id, default: []].append(kind)
                    }
                    if beatsEarlier {
                        bests[id, default: [:]][kind] = best.value
                    }
                }
            }
        }
        records = result
    }

    // MARK: Apple Health

    /// Start dates of Overlo4d and Health workouts, for the calendar, week streak and widget.
    var activityDates: [Date] { workouts.map(\.startedAt) + healthWorkouts.map(\.start) + cardio.map(\.start) }

    /// Takes the latest workouts from Health. Links Overlo4d workouts to the strength sessions that
    /// overlap them, and keeps the rest to show in History. Returns the IDs of Overlo4d's own Health
    /// copies that are now duplicates (recent linked workouts that still have a saved copy).
    func applyHealthWorkouts(_ samples: [HealthWorkout]) -> [UUID] {
        let all = notRecordedHere(samples)
        let plan = HealthLinking.plan(
            sessions: workouts.map { workout in
                LinkableSession(
                    id: workout.id,
                    interval: DateInterval(start: workout.startedAt, end: max(workout.endedAt ?? workout.startedAt, workout.startedAt)),
                    linkedHealthID: workout.linkedHealthID,
                    savedHealthID: workout.savedHealthID
                )
            },
            candidates: all.filter(\.isStrengthLike).map { (id: $0.id, interval: $0.interval) },
            now: .now
        )
        for index in workouts.indices {
            if let link = plan.links[workouts[index].id] { workouts[index].linkedHealthID = link }
        }
        let linked = Set(workouts.compactMap(\.linkedHealthID))
        healthWorkouts = all.filter { !linked.contains($0.id) }
        if !plan.links.isEmpty { save() }
        writeSnapshot()
        return plan.deletions
    }

    /// Leaves out copies of workouts and cardio already here (e.g. saved by the app before a restore).
    func notRecordedHere(_ samples: [HealthWorkout]) -> [HealthWorkout] {
        let recordIDs = Set(workouts.map(\.id) + cardio.map(\.id))
        let savedIDs = Set(workouts.compactMap(\.savedHealthID) + cardio.compactMap(\.savedHealthID))
        return samples.filter {
            !HealthLinking.isCopy(healthID: $0.id, externalID: $0.externalID, recordIDs: recordIDs, savedHealthIDs: savedIDs)
        }
    }

    /// Overlo4d's own copy in Health was deleted because a Watch session covers the workout.
    func healthCopyDeleted(_ healthID: UUID) {
        guard let index = workouts.firstIndex(where: { $0.savedHealthID == healthID }) else { return }
        workouts[index].savedHealthID = nil
        save()
    }

    /// Records how a finished workout reached Health: merged with a Watch session, or saved by Overlo4d.
    func setHealthLink(for workoutID: UUID, linked: UUID?, saved: UUID?) {
        guard let index = workouts.firstIndex(where: { $0.id == workoutID }) else { return }
        if let linked {
            workouts[index].linkedHealthID = linked
            healthWorkouts.removeAll { $0.id == linked }
        }
        if let saved { workouts[index].savedHealthID = saved }
        save()
        writeSnapshot()
    }

    // MARK: Plans

    func savePlan(_ plan: Plan) {
        if let index = plans.firstIndex(where: { $0.id == plan.id }) {
            plans[index] = plan
        } else {
            plans.append(plan)
        }
        save()
    }

    /// Saves the finished workout's exercises, sets and weights back to its plan.
    func applyPlanUpdate() {
        guard let planUpdate else { return }
        savePlan(planUpdate)
        self.planUpdate = nil
    }

    func deletePlan(_ plan: Plan) {
        plans.removeAll { $0.id == plan.id }
        save()
    }

    func duplicatePlan(_ plan: Plan) {
        var copy = plan
        copy.id = UUID()
        copy.name += " Copy"
        savePlan(copy)
    }

    func plan(from workout: Workout) -> Plan {
        Plan(
            name: workout.name,
            exercises: workout.exercises.map { exercise in
                var copy = exercise
                copy.id = UUID()
                copy.sets = exercise.sets.map { $0.copyForNewSet() }
                return copy
            }
            .withRenewedSupersets()
        )
    }

    /// Adds one plan per day of a ready-made routine. Returns how many were added.
    @discardableResult
    func addPlans(from template: PlanTemplate) -> Int {
        var added = 0
        for day in template.days {
            let exercises: [WorkoutExercise] = day.items.compactMap { item in
                // `self.`: the local `exercises` being built shadows the library here.
                guard let def = self.exercises.first(where: { !$0.isCustom && $0.name == item.exercise })
                    ?? self.exercises.first(where: { $0.name.caseInsensitiveCompare(item.exercise) == .orderedSame }) else { return nil }
                let timed = def.kind == .duration || def.kind == .distanceDuration
                // Start from last time's weight when the exercise has been done before.
                let lastWeight = previousSets(for: def.id).filter { $0.type == .normal }.compactMap(\.weight).max()
                let sets = (0..<item.sets).map { _ in
                    timed ? WorkoutSet(seconds: 45) : WorkoutSet(weight: def.kind == .weightReps ? lastWeight : nil, reps: item.reps)
                }
                return WorkoutExercise(exerciseID: def.id, sets: sets, restSeconds: item.rest)
            }
            guard !exercises.isEmpty else { continue }
            var name = day.name
            var copy = 2
            while plans.contains(where: { $0.name == name }) {
                name = "\(day.name) \(copy)"
                copy += 1
            }
            plans.append(Plan(name: name, exercises: exercises))
            added += 1
        }
        if added > 0 { save() }
        return added
    }

    /// The plan to train next: the one that has waited longest and whose muscles are rested.
    func upNext(now: Date = .now) -> (plan: Plan, pick: UpNext.Pick)? {
        guard !plans.isEmpty else { return nil }
        let candidates = plans.map { plan in
            UpNext.Candidate(
                id: plan.id,
                lastDone: sessions(of: plan).first?.startedAt,
                muscles: plan.exercises.compactMap { exercise($0.exerciseID) }.flatMap(\.primary).map(\.rawValue)
            )
        }
        var levels: [String: Double] = [:]
        for (muscle, status) in recovery(now: now) { levels[muscle.rawValue] = status.progress }
        guard let pick = UpNext.pick(candidates: candidates, recovery: levels, now: now),
              let plan = plans.first(where: { $0.id == pick.id }) else { return nil }
        return (plan, pick)
    }

    /// Workouts aimed for each week (Settings › Training); 0 when no goal is set.
    var weeklyGoal: Int { UserDefaults.standard.integer(forKey: "training.weeklyGoal") }

    /// The session before `workout` of the same plan (or with the same name), to compare against.
    func previousSession(like workout: Workout) -> Workout? {
        workouts.first { other in
            other.id != workout.id && other.startedAt < workout.startedAt
                && (workout.planID != nil ? other.planID == workout.planID : other.name == workout.name)
        }
    }

    // MARK: Recap

    /// Finished workouts reduced for the weekly recap.
    var sessionSummaries: [SessionSummary] {
        workouts.map { workout in
            var best: [UUID: Double] = [:]
            for exercise in workout.exercises where self.exercise(exercise.exerciseID)?.kind == .weightReps {
                let value = exercise.sets.filter { $0.type != .warmup }.map(\.estimatedOneRepMax).max() ?? 0
                if value > 0 { best[exercise.exerciseID] = max(best[exercise.exerciseID] ?? 0, value) }
            }
            return SessionSummary(
                start: workout.startedAt,
                duration: workout.duration,
                volume: workout.volume,
                sets: workout.completedSets.filter { $0.type != .warmup }.count,
                records: recordCount(in: workout),
                bestOneRepMax: best
            )
        }
    }

    func recap(weekOf date: Date) -> WeeklyRecap? {
        Recaps.recap(
            weekOf: date,
            sessions: sessionSummaries,
            activities: healthWorkouts.map { ActivitySummary(start: $0.start, duration: $0.duration, energy: $0.energy) }
                + cardio.map { ActivitySummary(start: $0.start, duration: $0.duration, energy: $0.kcal) }
        )
    }

    /// One exercise of a workout as `MuscleVolume`, the set-counting rule, sees it.
    func muscleVolumeWork(_ exercise: WorkoutExercise, as def: ExerciseDef) -> MuscleVolume.Work<Muscle> {
        let logged = exercise.sets.map { MuscleVolume.LoggedSet(isWarmUp: $0.type == .warmup, isDone: $0.isDone) }
        return MuscleVolume.Work(
            primary: def.primary,
            secondary: def.secondary,
            sets: MuscleVolume.workingSets(logged, isCardio: def.muscle == .cardio)
        )
    }

    private func muscleSets(in workout: Workout) -> [Muscle: Double] {
        MuscleVolume.totals(workout.exercises.compactMap { exercise in
            self.exercise(exercise.exerciseID).map { muscleVolumeWork(exercise, as: $0) }
        })
    }

    /// Sets per muscle per week in `interval`, counted by `MuscleVolume`. Intervals shorter than a
    /// week aren't scaled up.
    func weeklyMuscleSets(in interval: DateInterval) -> [Muscle: Double] {
        var counts: [Muscle: Double] = [:]
        for workout in workouts where workout.startedAt >= interval.start && workout.startedAt < interval.end {
            counts.merge(muscleSets(in: workout), uniquingKeysWith: +)
        }
        // A month still running is averaged over the part that has passed.
        let elapsed = min(interval.end, .now).timeIntervalSince(interval.start)
        return MuscleVolume.perWeek(counts, over: elapsed)
    }

    /// Days in `interval` on which each muscle was a main mover.
    func muscleTrainingDays(in interval: DateInterval) -> [Muscle: Int] {
        var days: [Muscle: Set<Date>] = [:]
        for workout in workouts where workout.startedAt >= interval.start && workout.startedAt < interval.end {
            let day = Calendar.current.startOfDay(for: workout.startedAt)
            for exercise in workout.exercises where exercise.sets.contains(where: { $0.isDone && $0.type != .warmup }) {
                for muscle in self.exercise(exercise.exerciseID)?.primary ?? [] {
                    days[muscle, default: []].insert(day)
                }
            }
        }
        return days.mapValues(\.count)
    }

    // MARK: Recovery and milestones

    /// How rested each muscle trained in the last week is, from the sets `MuscleVolume` counts.
    func recovery(now: Date = .now) -> [Muscle: Recovery.Status] {
        let since = now.addingTimeInterval(-7 * 24 * 3600)
        var loads: [Recovery.Load] = []
        for workout in workouts where workout.startedAt >= since {
            let end = workout.endedAt ?? workout.startedAt
            loads += muscleSets(in: workout).map { Recovery.Load(muscle: $0.key.rawValue, date: end, sets: $0.value) }
        }
        var result: [Muscle: Recovery.Status] = [:]
        for (key, status) in Recovery.status(loads: loads, now: now) {
            if let muscle = Muscle(rawValue: key) { result[muscle] = status }
        }
        return result
    }

    /// Lifetime totals for milestones.
    var milestoneStats: MilestoneStats {
        MilestoneStats(
            workouts: workouts.count,
            volume: workouts.reduce(0) { $0 + $1.volume },
            hours: workouts.reduce(0) { $0 + $1.duration } / 3600,
            bestStreak: Streaks.longestWeekRun(activityDates),
            records: records.count,
            sets: workouts.reduce(0) { $0 + $1.completedSets.filter { $0.type != .warmup }.count }
        )
    }

    /// Milestone levels the workout just reached, by comparing totals with and without it.
    func milestonesReached(by workout: Workout) -> [Milestone] {
        guard workouts.contains(where: { $0.id == workout.id }) else { return [] }
        let after = milestoneStats
        var before = after
        before.workouts -= 1
        before.volume -= workout.volume
        before.hours -= workout.duration / 3600
        before.records -= recordCount(in: workout)
        before.sets -= workout.completedSets.filter { $0.type != .warmup }.count
        var dates = activityDates
        if let index = dates.firstIndex(of: workout.startedAt) { dates.remove(at: index) }
        before.bestStreak = Streaks.longestWeekRun(dates)
        return Milestones.newlyReached(before: before, after: after)
    }

    // MARK: Stats

    /// Start of the week containing `date`.
    func weekStart(_ date: Date) -> Date {
        Calendar.current.dateInterval(of: .weekOfYear, for: date)?.start ?? date
    }

    /// Consecutive weeks (ending this week or last week) with at least one workout.
    var weekStreak: Int {
        let weeks = Set(activityDates.map { weekStart($0) })
        var week = weekStart(.now)
        if !weeks.contains(week) {
            week = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: week) ?? week
        }
        var streak = 0
        while weeks.contains(week) {
            streak += 1
            week = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: week) ?? week
        }
        return streak
    }

    var snapshot: ActivitySnapshot {
        let since = Calendar.current.date(byAdding: .day, value: -60, to: .now) ?? .now
        let last = workouts.first.map {
            ActivitySnapshot.LastWorkout(
                name: $0.name,
                date: $0.startedAt,
                duration: $0.duration,
                volume: $0.volume,
                sets: $0.completedSets.count,
                records: recordCount(in: $0)
            )
        }
        return ActivitySnapshot(
            workoutDates: activityDates.filter { $0 >= since },
            weekStreak: weekStreak,
            lastWorkout: last,
            weeklyGoal: weeklyGoal > 0 ? weeklyGoal : nil
        )
    }

    /// Adds workouts read from another app's export, with the exercises they need.
    func addImported(workouts added: [Workout], exercises newExercises: [ExerciseDef]) {
        exercises += newExercises
        workouts = (workouts + added).sorted { $0.startedAt > $1.startedAt }
        recomputeRecords()
        save()
        writeSnapshot()
    }

    /// Redraws the Training widget after a change outside lifting workouts.
    func refreshWidgets() {
        writeSnapshot()
    }

    /// Shares a summary with the Training widget.
    /// Rewrites the Training widget's data, e.g. after the weekly goal changed.
    func refreshWidgetSnapshot() {
        writeSnapshot()
    }

    private func writeSnapshot() {
        SharedStorage.save(snapshot, to: SharedStorage.activityFile)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.training)
    }
}
