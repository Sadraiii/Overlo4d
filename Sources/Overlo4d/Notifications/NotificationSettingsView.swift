import Overlo4dCore
import Overlo4dKit
import SwiftUI
import UIKit
import UserNotifications

/// The row in Settings that opens every reminder in one place.
struct NotificationSettingsLink: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reminders").eyebrow(11.5)
            NavigationLink {
                NotificationSettingsView()
            } label: {
                HStack {
                    Label("Notifications", systemImage: "bell.badge.fill")
                        .font(Typo.body(15, .semibold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink3)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .card(padding: 12, cornerRadius: 18)
        }
    }
}

struct NotificationSettingsView: View {
    @Environment(GymStore.self) private var gym
    @Environment(FoodStore.self) private var food
    @Environment(SleepStore.self) private var sleep
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ReminderSettings.Keys.trainingOn) private var trainingOn = false
    @AppStorage(ReminderSettings.Keys.breakNudgeDays) private var breakNudgeDays = 0
    @AppStorage(ReminderSettings.Keys.weeklyReport) private var weeklyReport = false
    @AppStorage(ReminderSettings.Keys.preferences) private var preferencesText = ""
    @State private var isDenied = false

    private static let breakOptions = [0, 2, 3, 4, 5, 7]

    private var preferences: ReminderPreferences { ReminderSettings.decode(preferencesText) }

    /// A binding into the saved preferences. Switching something on asks for permission.
    private func preference<Value>(_ keyPath: WritableKeyPath<ReminderPreferences, Value>) -> Binding<Value> {
        Binding(
            get: { preferences[keyPath: keyPath] },
            set: { value in
                var next = ReminderSettings.preferences
                next[keyPath: keyPath] = value
                ReminderSettings.preferences = next
                if value as? Bool == true { ReminderSettings.requestPermission() }
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if isDenied { deniedNotice }
                trainingSection
                foodSection
                sleepSection
                quietSection
            }
            .padding(16)
        }
        .background(Theme.paper)
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: scenePhase) {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            isDenied = settings.authorizationStatus == .denied
        }
        .onChange(of: preferencesText) { ReminderScheduler.shared.refresh() }
        .onChange(of: trainingOn) { _, isOn in
            if isOn {
                // Start with Monday, Wednesday and Friday rather than nothing.
                if ReminderSettings.schedule.isEmpty {
                    preference(\.schedule).wrappedValue = TrainingSchedule(weekdays: [2, 4, 6], minutes: ReminderSettings.defaultTrainingMinutes)
                }
                ReminderSettings.requestPermission()
            }
            ReminderScheduler.shared.refresh()
        }
        .onChange(of: breakNudgeDays) { _, days in
            if days > 0 { ReminderSettings.requestPermission() }
            ReminderScheduler.shared.refresh()
        }
        .onChange(of: weeklyReport) { _, isOn in
            if isOn { ReminderSettings.requestPermission() }
            ReminderScheduler.shared.refresh()
        }
    }

    private var deniedNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notifications are turned off for Overlo4d, so none of these will arrive.")
                .font(Typo.body(14, .semibold))
                .foregroundStyle(Theme.ink)
            Button("Open iOS Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(Typo.body(14, .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, cornerRadius: 18)
    }

    // MARK: Training

    private var trainingSection: some View {
        ReminderSection(title: "Training") {
            ReminderToggle(title: "Training days", detail: "A reminder on the days you plan to train.", isOn: $trainingOn)
            if trainingOn {
                TrainingScheduleRows(schedule: scheduleBinding, plans: gym.plans.map { ($0.id, $0.name) })
                CalendarButtons(schedule: scheduleBinding.wrappedValue, plans: gym.plans.map { ($0.id, $0.name) })
            }
            ReminderDivider()
            ReminderRow(title: "After a break") {
                Picker("After a break", selection: $breakNudgeDays) {
                    ForEach(Self.breakOptions, id: \.self) { days in
                        Text(days == 0 ? "Off" : "\(days) days").tag(days)
                    }
                }
            }
            ReminderDivider()
            ReminderToggle(title: "Keep my streak", detail: "On the week's last day, if you haven't trained yet.",
                           isOn: preference(\.streakOn))
            if preferences.streakOn { ReminderTime(title: "Time", minutes: preference(\.streakMinutes)) }
            ReminderDivider()
            ReminderToggle(title: "Unfinished workout", detail: "If a workout is left running for 45 minutes.",
                           isOn: preference(\.unfinishedWorkoutOn))
            ReminderDivider()
            ReminderToggle(title: "Recovered", detail: "When the muscles you trained are estimated to be ready again.",
                           isOn: preference(\.recoveryOn))
            ReminderDivider()
            #if APP_STORE
            ReminderToggle(title: "Records from your Watch", detail: "New records and milestones from workouts finished on the Watch.",
                           isOn: preference(\.achievementsOn))
            ReminderDivider()
            #endif
            ReminderToggle(title: "Weekly report", detail: "A note when last week's report is ready.", isOn: $weeklyReport)
        }
    }

    private var scheduleBinding: Binding<TrainingSchedule> {
        Binding(
            get: { preferences.schedule ?? ReminderSettings.schedule },
            set: { preference(\.schedule).wrappedValue = $0 }
        )
    }

    // MARK: Food and water

    private var foodSection: some View {
        @Bindable var food = food
        return ReminderSection(title: "Food and water") {
            ReminderToggle(title: "Meals", detail: "Skipped once the meal is logged.", isOn: $food.remindsMeals)
            if food.remindsMeals {
                ReminderTime(title: Meal.breakfast.label, minutes: preference(\.breakfastMinutes))
                ReminderTime(title: Meal.lunch.label, minutes: preference(\.lunchMinutes))
                ReminderTime(title: Meal.dinner.label, minutes: preference(\.dinnerMinutes))
            }
            ReminderDivider()
            ReminderToggle(title: "Water", detail: "Stops for the day once you reach your goal.", isOn: preference(\.waterOn))
            if preferences.waterOn {
                ReminderRow(title: "Every") {
                    Picker("Every", selection: preference(\.waterEveryHours)) {
                        ForEach([1, 2, 3, 4], id: \.self) { hours in
                            Text(hours == 1 ? "1 hour" : "\(hours) hours").tag(hours)
                        }
                    }
                }
                ReminderTime(title: "From", minutes: preference(\.waterFromMinutes))
                ReminderTime(title: "Until", minutes: preference(\.waterUntilMinutes))
            }
            ReminderDivider()
            ReminderToggle(title: "Protein", detail: "If you're well short of your goal. Needs a nutrition goal.",
                           isOn: preference(\.proteinOn))
            if preferences.proteinOn { ReminderTime(title: "Time", minutes: preference(\.proteinMinutes)) }
        }
    }

    // MARK: Sleep and limits

    private var sleepSection: some View {
        @Bindable var sleep = sleep
        return ReminderSection(title: "Sleep") {
            ReminderToggle(title: "Wind down and bedtime",
                           detail: "Bed at \(SleepStore.clock(sleep.bedtimeMinutes)), from your alarm and sleep goal.",
                           isOn: $sleep.remindersOn)
            ReminderDivider()
            ReminderToggle(title: "Morning check-in", detail: "Half an hour after your alarm.", isOn: $sleep.morningCheckInOn)
            ReminderDivider()
            ReminderToggle(title: "Caffeine cut-off", detail: "8 hours before bedtime.", isOn: $sleep.caffeineReminderOn)
        }
    }

    private var quietSection: some View {
        ReminderSection(title: "Not too much") {
            ReminderToggle(title: "Quiet hours", detail: "No water, protein, streak or break reminders.",
                           isOn: preference(\.quietHoursOn))
            if preferences.quietHoursOn {
                ReminderTime(title: "From", minutes: preference(\.quietFromMinutes))
                ReminderTime(title: "Until", minutes: preference(\.quietUntilMinutes))
            }
            ReminderDivider()
            ReminderRow(title: "Most of those a day") {
                Picker("Most of those a day", selection: preference(\.nudgesPerDay)) {
                    ForEach([1, 2, 3, 5, 8], id: \.self) { Text("\($0)").tag($0) }
                }
            }
        }
    }
}

/// Days of the week to train, then a time and plan for each chosen day.
private struct TrainingScheduleRows: View {
    @Binding var schedule: TrainingSchedule
    let plans: [(id: UUID, name: String)]

    /// Weekday numbers in the calendar's order.
    private var weekdays: [Int] {
        (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 + 1 }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(weekdays, id: \.self) { day in
                let selected = schedule.weekdays.contains(day)
                Button {
                    toggle(day)
                } label: {
                    Text(Calendar.current.veryShortWeekdaySymbols[day - 1])
                        .font(Typo.body(14, .bold))
                        .foregroundStyle(selected ? Theme.accentInk : Theme.ink2)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(selected ? Theme.accent : Theme.fill, in: .circle)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        ForEach(weekdays.compactMap { day in schedule.slots.first { $0.weekday == day } }, id: \.weekday) { slot in
            VStack(spacing: 0) {
                ReminderTime(title: Calendar.current.weekdaySymbols[slot.weekday - 1], minutes: minutes(of: slot))
                if !plans.isEmpty {
                    ReminderRow(title: "Plan") {
                        Picker("Plan", selection: plan(of: slot)) {
                            Text("Up next").tag(UUID?.none)
                            ForEach(plans, id: \.id) { Text($0.name).tag(UUID?.some($0.id)) }
                        }
                    }
                }
            }
        }
    }

    private func toggle(_ day: Int) {
        if schedule.weekdays.contains(day) {
            schedule.remove(weekday: day)
        } else {
            let minutes = schedule.slots.first?.minutes ?? ReminderSettings.defaultTrainingMinutes
            schedule.set(.init(weekday: day, minutes: minutes))
        }
    }

    private func minutes(of slot: TrainingSchedule.Slot) -> Binding<Int> {
        Binding(get: { slot.minutes }, set: { schedule.set(.init(weekday: slot.weekday, minutes: $0, planID: slot.planID)) })
    }

    private func plan(of slot: TrainingSchedule.Slot) -> Binding<UUID?> {
        Binding(get: { slot.planID }, set: { schedule.set(.init(weekday: slot.weekday, minutes: slot.minutes, planID: $0)) })
    }
}

// MARK: Rows

private struct ReminderSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).eyebrow(11.5)
            VStack(spacing: 0) { content }
                .card(padding: 0, cornerRadius: 18)
        }
    }
}

private struct ReminderDivider: View {
    var body: some View {
        Rectangle().fill(Theme.line).frame(height: 1)
    }
}

private struct ReminderToggle: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.body(15, .semibold))
                Text(detail)
                    .font(Typo.body(13))
                    .foregroundStyle(Theme.ink3)
            }
        }
        .padding(14)
    }
}

private struct ReminderRow<Control: View>: View {
    let title: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack {
            Text(title).font(Typo.body(15, .semibold))
            Spacer()
            control.pickerStyle(.menu)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }
}

/// A time of day stored as minutes after midnight.
private struct ReminderTime: View {
    let title: String
    @Binding var minutes: Int

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now },
            set: { minutes = Calendar.current.component(.hour, from: $0) * 60 + Calendar.current.component(.minute, from: $0) }
        )
    }

    var body: some View {
        DatePicker(title, selection: time, displayedComponents: .hourAndMinute)
            .font(Typo.body(15, .semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
    }
}
