#if APP_STORE
import Foundation

extension GymStore {
    /// Does what a Lock Screen or Dynamic Island button asks, with or without the workout screen open.
    func perform(_ control: WorkoutControl, rest: RestTimer) async {
        guard var workout = activeWorkout else { return }
        switch control {
        case .tickSet:
            guard let next = workout.exercises.upNext,
                  let index = workout.exercises.firstIndex(where: { $0.id == next.id }),
                  let set = next.sets.firstIndex(where: { !$0.isDone }),
                  // The button is only offered for a set with values; an empty one is left for the app.
                  next.sets[set].hasValues
            else { return }
            workout.exercises[index].sets[set].isDone = true
            if rest.autoStart, let seconds = workout.exercises.restAfterSet(at: index) {
                rest.start(seconds: seconds)
            }
            externalEdits += 1
        case .adjustRest(let seconds):
            rest.adjust(by: seconds)
        case .skipRest:
            rest.stop()
        }
        updateActive(workout, rest: rest.interval, restPaused: rest.pausedRemaining)
        ReminderScheduler.shared.refresh()
        // The app may be suspended again as soon as this returns.
        await LiveActivityManager.shared.waitForUpdate()
    }
}
#endif
