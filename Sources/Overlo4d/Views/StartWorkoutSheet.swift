import Overlo4dCore
import Overlo4dKit
import SwiftUI
import WidgetKit

/// What the start sheet hands back: begin a workout with these exercises.
struct StartRequest {
    let name: String
    let exercises: [WorkoutExercise]
    let restSeconds: Int?
    var planID: UUID?
}

/// Start a workout: empty, a repeat of the last one, or a plan.
struct StartWorkoutSheet: View {
    @Environment(GymStore.self) private var gym
    @Environment(\.dismiss) private var dismiss
    let onStart: (StartRequest) -> Void

    enum Choice: Hashable {
        case empty, last, plan(UUID)
    }

    @State private var choice = Choice.empty
    @State private var name = ""
    @State private var restSeconds: Int?
    /// The plan Up next recommends, preselected when the sheet opens.
    @State private var suggestedPlan: UUID?

    private static let restOptions = [0, 60, 90, 120, 180]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Name").eyebrow(11.5)
                        TextField(suggestedName, text: $name)
                            .font(Typo.display(32))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .card(padding: 0, cornerRadius: 18)
                            .submitLabel(.done)
                            .accessibilityLabel("Workout name")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Start from").eyebrow(11.5)
                        VStack(spacing: 0) {
                            option(.empty, symbol: "plus", title: "Empty workout", detail: nil)
                            if let last = gym.workouts.first {
                                Divider().overlay(Theme.line)
                                option(
                                    .last,
                                    symbol: "arrow.counterclockwise",
                                    title: "Repeat last",
                                    detail: "\(last.name) · \(last.startedAt.formatted(.dateTime.weekday(.abbreviated).day().month()))"
                                )
                            }
                            ForEach(gym.plans) { plan in
                                Divider().overlay(Theme.line)
                                option(
                                    .plan(plan.id),
                                    symbol: "list.bullet",
                                    title: plan.name,
                                    detail: plan.id == suggestedPlan
                                        ? "Suggested · \(Self.count(plan.exercises.count, "exercise"))"
                                        : Self.size(of: plan)
                                )
                            }
                        }
                        .card(padding: 0, cornerRadius: 18)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Rest timer").eyebrow(11.5)
                        HStack(spacing: 8) {
                            ForEach(restChoices, id: \.self) { seconds in
                                restButton(seconds)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .navigationTitle("Start workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: start) {
                    Label(choice == .empty ? "Start empty workout" : "Start", systemImage: "play.fill")
                }
                .buttonStyle(.bigPrimary)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .background(Theme.paper)
            }
        }
        .sensoryFeedback(.selection, trigger: choice)
        .onAppear {
            guard suggestedPlan == nil, let next = gym.upNext() else { return }
            suggestedPlan = next.plan.id
            choice = .plan(next.plan.id)
        }
    }

    /// The usual rests, plus the default from Settings so one is always selected.
    private var restChoices: [Int] {
        Set(Self.restOptions + [gym.defaultRestSeconds]).sorted()
    }

    private func restButton(_ seconds: Int) -> some View {
        let selected = (restSeconds ?? gym.defaultRestSeconds) == seconds
        return Button {
            restSeconds = seconds
        } label: {
            Text(Fmt.rest(seconds))
                .font(Typo.body(14, .semibold))
                .foregroundStyle(selected ? Theme.paper : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Theme.ink : .clear, in: .capsule)
                .overlay(Capsule().strokeBorder(selected ? .clear : Theme.line2, lineWidth: 1))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private static func count(_ number: Int, _ word: String) -> String {
        "\(number) \(word)\(number == 1 ? "" : "s")"
    }

    private static func size(of plan: Plan) -> String {
        let sets = plan.exercises.reduce(0) { $0 + $1.sets.count }
        return "\(count(plan.exercises.count, "exercise")) · \(count(sets, "set"))"
    }

    private var suggestedName: String {
        switch choice {
        case .empty: gym.defaultWorkoutName()
        case .last: gym.workouts.first?.name ?? gym.defaultWorkoutName()
        case .plan(let id): gym.plans.first { $0.id == id }?.name ?? gym.defaultWorkoutName()
        }
    }

    private func option(_ value: Choice, symbol: String, title: String, detail: String?) -> some View {
        let selected = choice == value
        return Button {
            choice = value
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(selected ? Theme.accentInk : Theme.ink)
                    .frame(width: 42, height: 42)
                    .background(selected ? Theme.accent : Theme.fill, in: .rect(cornerRadius: 13))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Typo.body(16, .semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                    if let detail {
                        Text(detail).font(Typo.body(13)).foregroundStyle(Theme.ink3).lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? Theme.accent : Theme.line2)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func start() {
        let exercises: [WorkoutExercise] = switch choice {
        case .empty: []
        case .last: gym.workouts.first?.exercises ?? []
        case .plan(let id): gym.plans.first { $0.id == id }?.exercises ?? []
        }
        let planID: UUID? = switch choice {
        case .empty: nil
        case .last: gym.workouts.first?.planID
        case .plan(let id): id
        }
        if let restSeconds { gym.defaultRestSeconds = restSeconds }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        onStart(StartRequest(name: trimmed.isEmpty ? suggestedName : trimmed, exercises: exercises, restSeconds: restSeconds, planID: planID))
    }
}

/// Accent colour and light/dark, the same options as Outdoor Office.
struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Accent.storageKey, store: SharedStorage.defaults) private var accent = Accent.violet.rawValue
    @AppStorage(AppearanceMode.storageKey, store: SharedStorage.defaults) private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Accent").eyebrow(11.5)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 16) {
                            ForEach(Accent.allCases) { option in
                                Button {
                                    accent = option.rawValue
                                } label: {
                                    VStack(spacing: 6) {
                                        Circle()
                                            .fill(option.swatch)
                                            .frame(width: 44, height: 44)
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(Theme.ink, lineWidth: 2.5)
                                                    .padding(-6)
                                                    .opacity(accent == option.rawValue ? 1 : 0)
                                            )
                                        Text(option.label)
                                            .font(Typo.body(12, .semibold))
                                            .foregroundStyle(Theme.ink2)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.6)
                                    }
                                    .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(accent == option.rawValue ? .isSelected : [])
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Appearance").eyebrow(11.5)
                        HStack(spacing: 4) {
                            ForEach(AppearanceMode.allCases) { mode in
                                let selected = appearance == mode.rawValue
                                Button {
                                    appearance = mode.rawValue
                                } label: {
                                    Text(mode.label)
                                        .font(Typo.body(14, .semibold))
                                        .foregroundStyle(selected ? Theme.ink : Theme.ink2)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(selected ? Theme.card : .clear, in: .rect(cornerRadius: 11))
                                        .shadow(color: selected ? Theme.shadow : .clear, radius: 2, y: 1)
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(selected ? .isSelected : [])
                            }
                        }
                        .padding(4)
                        .background(Theme.fill, in: .rect(cornerRadius: 15))
                    }

                    UnitsSettingsSection()

                    TrainingSettingsSection()

                    RestSettingsSection()

                    NotificationSettingsLink()

                    HealthSettingsSection()

                    ExerciseDemoSettingsSection()

                    BackupSettingsSection()

                    #if APP_STORE
                    AccountSettingsLink()
                    #endif

                    ExportSettingsSection()

                    ShortcutsSettingsSection()

                    #if !APP_STORE
                    PeptideSettingsSection()
                    #endif

                    AboutSection()
                }
                .padding(16)
            }
            .screenBackground()
            .tint(Theme.accent)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onChange(of: appearance) { WidgetCenter.shared.reloadAllTimelines() }
    }
}

/// Rest timer defaults: start automatically after each set, how long, and whether it ends with a sound.
struct RestSettingsSection: View {
    @AppStorage("rest.autoStart") private var autoStart = true
    @AppStorage("defaultRestSeconds") private var defaultRest = 90
    @AppStorage(RestTimer.soundKey) private var playsSound = true

    private static let options = [30, 45, 60, 90, 120, 150, 180, 240, 300]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rest timer").eyebrow(11.5)
            VStack(spacing: 0) {
                Toggle("Start after each set", isOn: $autoStart)
                    .font(Typo.body(15, .semibold))
                    .padding(14)
                Rectangle().fill(Theme.line).frame(height: 1)
                HStack {
                    Text("Default").font(Typo.body(15, .semibold))
                    Spacer()
                    Picker("Default", selection: $defaultRest) {
                        ForEach(Self.options, id: \.self) { Text(Fmt.rest($0)).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                Rectangle().fill(Theme.line).frame(height: 1)
                Toggle(isOn: $playsSound) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sound when it ends").font(Typo.body(15, .semibold))
                        Text("The phone still vibrates when this is off.")
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink3)
                    }
                }
                .padding(14)
            }
            .card(padding: 0, cornerRadius: 18)
        }
    }
}

/// Weekly workout goal, the progression suggestions shown during a workout and the Live Activity.
struct TrainingSettingsSection: View {
    @Environment(GymStore.self) private var gym
    @AppStorage(LiveActivityManager.enabledKey) private var showsLiveActivity = true
    @AppStorage("training.weeklyGoal") private var weeklyGoal = 0
    @AppStorage("progression.enabled") private var suggestions = true
    @AppStorage("progression.step") private var step = 0.0
    @AppStorage(ActiveWorkoutView.keepAwakeKey) private var keepsAwake = true

    /// Jumps offered, in the chosen unit; 0 = by equipment. Stored in kilograms.
    private var steps: [Double] {
        let unit = Units.weight
        let values: [Double] = unit == .kg ? [0, 0.5, 1, 1.25, 2, 2.5, 5] : [0, 1, 2.5, 5, 10]
        return values.map(unit.toKg)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Training").eyebrow(11.5)
            VStack(spacing: 0) {
                Stepper(value: $weeklyGoal, in: 0...14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Weekly goal").font(Typo.body(15, .semibold))
                        Text(weeklyGoal == 0 ? "Off" : "\(weeklyGoal) \(weeklyGoal == 1 ? "workout" : "workouts") a week")
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink3)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                // The Training widget shows progress toward the goal.
                .onChange(of: weeklyGoal) { gym.refreshWidgetSnapshot() }
                Rectangle().fill(Theme.line).frame(height: 1)
                Toggle(isOn: $suggestions) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Suggest what to lift").font(Typo.body(15, .semibold))
                        Text("More weight once every set hits its reps, lighter after a plateau.")
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink3)
                    }
                }
                .padding(14)
                if suggestions {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack {
                        Text("Weight step").font(Typo.body(15, .semibold))
                        Spacer()
                        Picker("Weight step", selection: $step) {
                            ForEach(steps, id: \.self) { value in
                                Text(value == 0 ? "By equipment" : Fmt.mass(value)).tag(value)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
                Rectangle().fill(Theme.line).frame(height: 1)
                Toggle(isOn: $showsLiveActivity) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lock Screen and Dynamic Island").font(Typo.body(15, .semibold))
                        Text("The workout's time, sets and rest countdown while you train.")
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink3)
                    }
                }
                .padding(14)
                .onChange(of: showsLiveActivity) { gym.liveActivitySettingChanged() }
                Rectangle().fill(Theme.line).frame(height: 1)
                Toggle(isOn: $keepsAwake) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keep screen awake").font(Typo.body(15, .semibold))
                        Text("While the workout screen is open.")
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink3)
                    }
                }
                .padding(14)
            }
            .card(padding: 0, cornerRadius: 18)
        }
    }
}
