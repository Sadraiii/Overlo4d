import Foundation
import Overlo4dCore

/// What a link or button does without opening a screen, shared by overlo4d:// links, notification
/// buttons and (in the store build) widget buttons and Siri.
@MainActor
struct QuickActions {
    let gym: GymStore
    let food: FoodStore
    let rest: RestTimer
    let reps: RepModel

    enum Result {
        /// What was done, for a short note ("Water: 3 of 8 glasses").
        case done(String)
        case failed(String)
    }

    /// Nil when the link opens a screen instead of doing something.
    func perform(_ link: AppLink) -> Result? {
        switch link {
        case .addReps(let count, let name):
            let names = reps.exercises.map(\.name)
            let index = name.map { AppLink.match(plan: $0, in: names) } ?? (names.isEmpty ? nil : 0)
            guard let index else {
                return .failed(name.map { "No rep counter exercise called \($0)" } ?? "Add an exercise to the rep counter first")
            }
            let exercise = reps.exercises[index]
            reps.add(count, to: exercise)
            return .done("+\(count) \(exercise.name) · \(reps.repsToday(for: exercise)) today")
        case .water(let glasses):
            let day = food.today
            let total = min(food.water(day) + glasses, 30)
            food.setWater(total, on: day)
            return .done("Water: \(total) of \(food.waterGoal) glasses")
        case .weight(let kg):
            food.logWeight(kg, on: food.today)
            return .done("Weight logged: \(kg.formatted(.number.precision(.fractionLength(0...1)))) kg")
        case .rest(let seconds):
            // With the default rest set to Off, asking for a rest still starts one.
            let length = seconds ?? (gym.defaultRestSeconds > 0 ? gym.defaultRestSeconds : 90)
            rest.start(seconds: length)
            // The Lock Screen and Dynamic Island follow, even if the workout screen isn't open.
            if let workout = gym.activeWorkout {
                gym.updateActive(workout, rest: rest.interval)
            }
            return .done("Rest: \(Duration.seconds(length).formatted(.time(pattern: .minuteSecond)))")
        default:
            return nil
        }
    }
}
