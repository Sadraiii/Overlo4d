import Foundation

/// The days of the week set aside for training, each with its own time and, optionally, a plan.
public struct TrainingSchedule: Codable, Sendable, Equatable {
    public struct Slot: Codable, Sendable, Equatable {
        /// Calendar weekday: 1 = Sunday … 7 = Saturday.
        public var weekday: Int
        /// Minutes after midnight.
        public var minutes: Int
        /// The plan to train that day; nil follows "Up next".
        public var planID: UUID?

        public init(weekday: Int, minutes: Int, planID: UUID? = nil) {
            self.weekday = weekday
            self.minutes = minutes
            self.planID = planID
        }
    }

    /// At most one slot per weekday, ordered by weekday.
    public private(set) var slots: [Slot]

    public init(slots: [Slot] = []) {
        var byDay: [Int: Slot] = [:]
        for slot in slots where (1...7).contains(slot.weekday) { byDay[slot.weekday] = slot }
        self.slots = byDay.values.sorted { $0.weekday < $1.weekday }
    }

    /// The same time on each of `weekdays`: how reminders were set before days had their own.
    public init(weekdays: Set<Int>, minutes: Int) {
        self.init(slots: weekdays.map { Slot(weekday: $0, minutes: minutes) })
    }

    public var isEmpty: Bool { slots.isEmpty }
    public var weekdays: Set<Int> { Set(slots.map(\.weekday)) }

    public func slot(on date: Date, calendar: Calendar = .current) -> Slot? {
        let weekday = calendar.component(.weekday, from: date)
        return slots.first { $0.weekday == weekday }
    }

    public mutating func set(_ slot: Slot) {
        self = TrainingSchedule(slots: slots + [slot])
    }

    public mutating func remove(weekday: Int) {
        slots.removeAll { $0.weekday == weekday }
    }

    /// Days that share a time and plan, so each group can be one repeating calendar event.
    public var groups: [(weekdays: [Int], minutes: Int, planID: UUID?)] {
        var groups: [(weekdays: [Int], minutes: Int, planID: UUID?)] = []
        for slot in slots {
            if let index = groups.firstIndex(where: { $0.minutes == slot.minutes && $0.planID == slot.planID }) {
                groups[index].weekdays.append(slot.weekday)
            } else {
                groups.append(([slot.weekday], slot.minutes, slot.planID))
            }
        }
        return groups
    }

    /// When the scheduled sessions start in the next `horizonDays`, soonest first, leaving out
    /// times already past and today once a workout was done.
    public func upcoming(now: Date, trainedToday: Bool, horizonDays: Int, calendar: Calendar = .current) -> [(date: Date, slot: Slot)] {
        let today = calendar.startOfDay(for: now)
        return (0..<max(horizonDays, 0)).compactMap { offset in
            guard !(offset == 0 && trainedToday),
                  let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let slot = slot(on: day, calendar: calendar),
                  let date = WorkoutReminders.time(on: day, minutes: slot.minutes, calendar: calendar),
                  date > now
            else { return nil }
            return (date, slot)
        }
    }
}
