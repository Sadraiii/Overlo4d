import Foundation
import Overlo4dCore
import Overlo4dKit

/// Writes what the Today, Recovery, Sleep, Dashboard and Milestones widgets show.
@MainActor
enum DaySnapshotWriter {
    private static let horizonDays = 14
    private static let nightCount = 7
    private static let milestoneCount = 4

    static func write(gym: GymStore, sleep: SleepStore, food: FoodStore, now: Date = .now) {
        let upNext = gym.upNext(now: now)?.plan
        let planNames = Dictionary(gym.plans.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let schedule = UserDefaults.standard.bool(forKey: ReminderSettings.Keys.trainingOn)
            ? ReminderSettings.schedule : TrainingSchedule()
        // From the start of the day, so today's session stays listed after its time.
        let sessions = schedule.upcoming(now: Calendar.current.startOfDay(for: now), trainedToday: false, horizonDays: horizonDays)
            .map { DaySnapshot.Session(date: $0.date, planName: $0.slot.planID.flatMap { planNames[$0] }) }
        let report = sleep.report(now: now)

        DaySnapshot(
            sessions: sessions,
            upNext: upNext?.name,
            upNextDetail: upNext.map { $0.exercises.count == 1 ? "1 exercise" : "\($0.exercises.count) exercises" },
            muscles: gym.recovery(now: now).map { muscle, status in
                // Recovery only reports the end and how far along it is; the start follows from both.
                let remaining = max(0, status.readyAt.timeIntervalSince(now))
                let total = status.progress < 1 ? remaining / (1 - status.progress) : 0
                return DaySnapshot.Muscle(name: muscle.label, trainedAt: status.readyAt.addingTimeInterval(-total),
                                          readyAt: status.readyAt)
            },
            // A locked phone can't read the sleep file: keep what the widget already shows.
            nights: sleep.isUnreadable ? DaySnapshot.load().nights : sleep.nights.prefix(nightCount).reversed().map {
                DaySnapshot.Night(day: $0.day, score: sleep.score($0, report: report), asleep: $0.asleep)
            },
            sleepGoal: sleep.goal,
            milestones: nextMilestones(gym.milestoneStats(food: food, sleep: sleep))
        ).save()
    }

    /// The milestones closest to their next level.
    private static func nextMilestones(_ stats: MilestoneStats) -> [DaySnapshot.Goal] {
        Milestones.all(stats)
            .filter { $0.next != nil && (!$0.kind.isHabit || $0.value > 0) }
            .sorted { $0.progress > $1.progress }
            .prefix(milestoneCount)
            .map { milestone in
                let kind = milestone.kind
                return DaySnapshot.Goal(
                    title: kind.title, symbol: kind.symbol,
                    detail: "\(kind.format(milestone.value)) of \(kind.format(milestone.next ?? milestone.value))",
                    progress: milestone.progress
                )
            }
    }
}
