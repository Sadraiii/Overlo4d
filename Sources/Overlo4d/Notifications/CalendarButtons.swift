import EventKit
import EventKitUI
import Overlo4dCore
import Overlo4dKit
import SwiftUI

/// Puts the training days in the calendar. The system's editor shows the event before it is saved
/// and needs no calendar permission; Overlo4d never reads the calendar.
struct CalendarButtons: View {
    let schedule: TrainingSchedule
    let plans: [(id: UUID, name: String)]
    @State private var draft: Draft?

    private struct Draft: Identifiable {
        let id = UUID()
        let weekdays: [Int]
        let minutes: Int
        let title: String
    }

    private var drafts: [Draft] {
        schedule.groups.map { group in
            let plan = plans.first { $0.id == group.planID }?.name
            return Draft(weekdays: group.weekdays, minutes: group.minutes, title: plan ?? "Training")
        }
    }

    var body: some View {
        ForEach(drafts) { item in
            Button {
                draft = item
            } label: {
                Label("Add \(days(item.weekdays)) to Calendar", systemImage: "calendar.badge.plus")
                    .font(Typo.body(14, .bold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
        }
        .sheet(item: $draft) { item in
            EventEditor(weekdays: item.weekdays, minutes: item.minutes, title: item.title) { draft = nil }
                .ignoresSafeArea()
        }
    }

    private func days(_ weekdays: [Int]) -> String {
        WorkoutReminders.summary(Set(weekdays))
    }
}

private struct EventEditor: UIViewControllerRepresentable {
    let weekdays: [Int]
    let minutes: Int
    let title: String
    let finished: () -> Void

    private static let duration: TimeInterval = 60 * 60

    func makeCoordinator() -> Coordinator { Coordinator(finished: finished) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = title
        let start = firstStart()
        event.startDate = start
        event.endDate = start.addingTimeInterval(Self.duration)
        event.recurrenceRules = [EKRecurrenceRule(
            recurrenceWith: .weekly, interval: 1,
            daysOfTheWeek: weekdays.compactMap { EKWeekday(rawValue: $0).map { EKRecurrenceDayOfWeek($0) } },
            daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil,
            setPositions: nil, end: nil
        )]
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    /// The next of the chosen days at the chosen time.
    private func firstStart() -> Date {
        let calendar = Calendar.current
        let next = weekdays.compactMap { weekday in
            calendar.nextDate(after: .now, matching: DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: weekday),
                              matchingPolicy: .nextTime)
        }
        return next.min() ?? .now
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency EKEventEditViewDelegate {
        let finished: () -> Void

        init(finished: @escaping () -> Void) {
            self.finished = finished
        }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            finished()
        }
    }
}
