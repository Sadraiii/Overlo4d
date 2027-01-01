#if APP_STORE
import Foundation
import Overlo4dCore
import Overlo4dKit
import WatchConnectivity
import WidgetKit

/// Sends plans to the Apple Watch app and adds the workouts done on it. Store build only: the xtool
/// build has no Watch app.
@MainActor
final class PhoneWatchBridge: NSObject {
    static let shared = PhoneWatchBridge()

    private weak var gym: GymStore?
    private weak var health: HealthManager?
    private weak var sleep: SleepStore?
    private weak var food: FoodStore?
    /// Workouts that arrived while the workout log couldn't be read, added once it has been.
    private var waiting: [WatchSession] = []

    /// Call at launch and again when the stores are reloaded.
    func connect(gym: GymStore, health: HealthManager, sleep: SleepStore, food: FoodStore) {
        self.gym = gym
        self.health = health
        self.sleep = sleep
        self.food = food
        if !gym.isUnreadable {
            let arrived = waiting
            waiting = []
            arrived.forEach(add)
        }
        guard WCSession.isSupported(), WCSession.default.delegate == nil else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Replaces the Watch's plans with the current ones.
    func send() {
        let session = WCSession.default
        guard let gym, !gym.isUnreadable, WCSession.isSupported(), session.activationState == .activated, session.isWatchAppInstalled
        else { return }
        let plans = gym.plans.map { plan in
            WatchPlan(id: plan.id, name: plan.name, exercises: plan.exercises.compactMap { row in
                guard let exercise = gym.exercise(row.exerciseID) else { return nil }
                // The plan's own values, or what was lifted last time where it has none.
                let previous = gym.previousSets(for: row.exerciseID)
                let sets = gym.deloaded(row.sets).enumerated().map { index, set in
                    let last = index < previous.count ? previous[index] : previous.last
                    return WatchSet(type: set.type.rawValue, weight: set.weight ?? last?.weight,
                                    reps: set.reps ?? last?.reps, seconds: set.seconds ?? last?.seconds,
                                    assistance: set.assistance ?? last?.assistance, meters: set.meters ?? last?.meters)
                }
                return WatchExercise(exerciseID: row.exerciseID, name: exercise.name, restSeconds: row.restSeconds,
                                     sets: sets, kind: exercise.kind)
            })
        }
        let state = WatchState(plans: plans, upNextID: gym.upNext()?.plan.id, unit: SharedUnit.label)
        // Fails only when the Watch is unreachable for good; the next change sends it again.
        try? session.updateApplicationContext(WatchMessage.encode(state))
    }

    private func add(_ done: WatchSession) {
        guard let gym else { return }
        guard !gym.isUnreadable else {
            waiting.append(done)
            return
        }
        guard !gym.workouts.contains(where: { $0.id == done.id }) else { return }
        let exercises = done.exercises.compactMap { row -> WorkoutExercise? in
            let sets = row.sets.filter(\.isDone).map { set in
                var result = WorkoutSet()
                result.type = SetType(rawValue: set.type) ?? .normal
                result.weight = set.weight
                result.reps = set.reps
                result.seconds = set.seconds
                result.assistance = set.assistance
                result.meters = set.meters
                result.isDone = true
                return result
            }
            guard !sets.isEmpty else { return nil }
            var exercise = WorkoutExercise(exerciseID: row.exerciseID, sets: sets)
            exercise.restSeconds = row.restSeconds
            return exercise
        }
        guard !exercises.isEmpty else { return }
        var workout = Workout(name: done.name, startedAt: done.startedAt, exercises: exercises)
        workout.id = done.id
        workout.endedAt = done.endedAt ?? done.startedAt
        workout.planID = done.planID
        workout.savedHealthID = done.healthID
        gym.addImported(workouts: [workout], exercises: [])
        ReminderScheduler.shared.announceAchievements(of: workout, gym: gym)
        ReminderScheduler.shared.refresh()
        if let sleep, let food { DaySnapshotWriter.write(gym: gym, sleep: sleep, food: food) }
        WidgetCenter.shared.reloadAllTimelines()
        send()
        if done.healthID == nil, let health {
            Task { await HealthSync.finished(workout, gym: gym, health: health) }
        }
    }
}

extension PhoneWatchBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in send() }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let done = WatchMessage.session(from: userInfo) else { return }
        Task { @MainActor in add(done) }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Another Watch was paired: activate for it.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
#endif
