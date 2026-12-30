import Overlo4dCore
import Overlo4dKit
import SwiftUI
import UIKit
import WidgetKit

enum AppTab: Hashable {
    case home, plans, start, history, progress
}

/// App-level UI state that lives outside the accent-coloured view tree.
@MainActor
@Observable
final class AppUI {
    var showingSettings = false
    /// The rep counter, pushed on Home.
    var showingReps = false
    /// The food diary, pushed on Home.
    var showingFood = false
    /// Bumped after a backup is restored, so the stores reload their files.
    var dataVersion = 0
    /// A sheet opened from anywhere: a Home shortcut, a overlo4d:// link or the Home Screen menu.
    var sheet: AppSheet?
}

enum AppSheet: String, Identifiable {
    case cardio, plates, timer, report

    var id: String { rawValue }
}

/// A link that arrived before the interface was ready (the Home Screen menu on a cold start).
@MainActor
@Observable
final class LinkInbox {
    static let shared = LinkInbox()
    var link: AppLink?
}

/// Start workout, Log cardio and Rep counter when the app icon is held on the Home Screen.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let item = options.shortcutItem { SceneDelegate.open(item) }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem) async -> Bool {
        Self.open(shortcutItem)
    }

    /// Menu items carry their overlo4d:// link as the type.
    @MainActor @discardableResult
    static func open(_ item: UIApplicationShortcutItem) -> Bool {
        guard let url = URL(string: item.type), let link = AppLink.parse(url) else { return false }
        LinkInbox.shared.link = link
        return true
    }
}

@main
struct Overlo4dApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var reps = RepModel()
    @State private var gym: GymStore
    @State private var rest: RestTimer
    @State private var ui = AppUI()
    @State private var health = HealthManager()
    @State private var clock = IntervalClock()
    @State private var food = FoodStore()
    @State private var sleep = SleepStore()
    @State private var bodyStore = BodyStore()
    @State private var programs = ProgramStore()
    @State private var backup = BackupStore()
    @AppStorage(Accent.storageKey, store: SharedStorage.defaults) private var accent = Accent.violet.rawValue
    @AppStorage(AppearanceMode.storageKey, store: SharedStorage.defaults) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(Units.key, store: SharedStorage.defaults) private var unit = WeightUnit.kg.rawValue
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Typo.registerFonts()
        Self.styleNavigationBars()
        RetiredData.remove()
        let gym = GymStore()
        let rest = RestTimer()
        _gym = State(initialValue: gym)
        _rest = State(initialValue: rest)
        // Here rather than in a view: a Lock Screen button can launch the app without showing one.
        connectLockScreenControls(gym: gym, rest: rest)
    }

    @State private var showPicker = false

    private func seed(_ shot: String) {
        let names = ["Bench Press (Barbell)", "Romanian Deadlift (Barbell)"]
        let exercises = names.compactMap { name in gym.exercises.first { $0.name == name } }.map {
            WorkoutExercise(exerciseID: $0.id, sets: [WorkoutSet(weight: 80, reps: 8), WorkoutSet(weight: 80, reps: 8)],
                            repRange: .init(low: 8, high: 12))
        }
        gym.savePlan(Plan(name: "Push day", exercises: exercises))
        let plan = gym.plans.last!
        switch shot {
        case "workout":
            gym.startWorkout(from: plan)
            rest.start(seconds: 90)
        case "summary":
            gym.startWorkout(from: plan)
            var workout = gym.activeWorkout!
            for i in workout.exercises.indices {
                for j in workout.exercises[i].sets.indices {
                    workout.exercises[i].sets[j].weight = 85
                    workout.exercises[i].sets[j].isDone = true
                }
            }
            _ = gym.finishWorkout(workout)
            gym.isPresentingWorkout = true
        case "settings": ui.showingSettings = true
        case "picker":
            gym.startWorkout(from: plan)
            _ = gym.finishWorkout(gym.activeWorkout.map { w in var w = w; w.exercises[0].sets[0].isDone = true; return w }!)
            gym.isPresentingWorkout = false
            showPicker = true
        default: break
        }
    }

    private func connectLockScreenControls(gym: GymStore, rest: RestTimer) {
        #if APP_STORE
        WorkoutControls.handler = { [weak gym, weak rest] control in
            guard let gym, let rest else { return }
            await gym.perform(control, rest: rest)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(reps)
                .environment(gym)
                .environment(rest)
                .environment(ui)
                .environment(health)
                .environment(clock)
                .environment(food)
                .environment(sleep)
                .environment(bodyStore)
                .environment(programs)
                .tint(Theme.accent)
                // Rebuild with the new accent colour or weight unit when it changes.
                .id("\(accent).\(unit)")
                .sheet(isPresented: $ui.showingSettings) { SettingsSheet().environment(health).environment(gym).environment(ui).environment(backup)
                        .environment(sleep).environment(food).environment(bodyStore).environment(programs).environment(reps) }
                .sheet(isPresented: $showPicker) { ExercisePicker { _ in }.environment(gym) }
                .preferredColorScheme(AppearanceMode(rawValue: appearance)?.colorScheme)
                .onAppear {
                    let shot = ProcessInfo.processInfo.environment["SHOT"]
                    if shot == nil { rest.requestPermission() } else { seed(shot!) }
                    food.health = health
                    bodyStore.health = health
                    food.scheduleMealReminders()
                }
                .onChange(of: ui.dataVersion) { reloadData() }
                .onChange(of: accent) { WidgetCenter.shared.reloadAllTimelines() }
                .onChange(of: health.isConnected) {
                    Task {
                        await HealthSync.refresh(gym: gym, health: health)
                        await sleep.refresh(health: health)
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            // Anything typed in the last moment is written before the app can be suspended.
            if phase != .active { gym.flush() }
            if phase != .inactive { TrainingReminders.reschedule(gym: gym) }
            if phase == .background {
                backup.backUpIfChanged()
                #if !APP_STORE
                PeptideReminders.refreshFromDisk()
                #endif
                // Leave the widgets showing exactly what the app last showed.
                WidgetCenter.shared.reloadAllTimelines()
            }
            // Pick up the new day (and any widget-side changes) when returning to the app.
            guard phase == .active else { return }
            reps.reload()
            Task {
                // After Health's refresh, which asks for sleep access the first time.
                await HealthSync.refresh(gym: gym, health: health)
                sleep.updateContext(gym: gym, food: food)
                await sleep.refresh(health: health)
            }
        }
    }

    /// Reads every store's file again after a restore.
    private func reloadData() {
        gym.cancelPendingSave()
        gym = GymStore()
        connectLockScreenControls(gym: gym, rest: rest)
        food = FoodStore()
        sleep = SleepStore()
        bodyStore = BodyStore()
        programs = ProgramStore()
        reps.reload()
        food.health = health
        bodyStore.health = health
        food.scheduleMealReminders()
        food.scheduleFastNotification()
        sleep.scheduleReminders()
        TrainingReminders.reschedule(gym: gym)
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await HealthSync.refresh(gym: gym, health: health)
            sleep.updateContext(gym: gym, food: food)
            await sleep.refresh(health: health)
        }
    }

    /// Navigation titles in bold Schibsted Grotesk, matching the in-page headings.
    private static func styleNavigationBars() {
        let appearance = UINavigationBar.appearance()
        if let large = UIFont(name: "SchibstedGrotesk-Bold", size: 32) {
            appearance.largeTitleTextAttributes = [.font: large, .kern: -0.6]
        }
        if let inline = UIFont(name: "SchibstedGrotesk-Bold", size: 17) {
            appearance.titleTextAttributes = [.font: inline]
        }
    }
}

/// What a link did, for the note at the top and for a shortcut waiting on an x-callback.
private enum LinkOutcome {
    /// Opened a screen.
    case shown
    /// Did something; the text says what ("Water: 3 of 8 glasses").
    case done(String)
    case failed(String)
}

struct RootView: View {
    @Environment(GymStore.self) private var gym
    @Environment(AppUI.self) private var ui
    @Environment(FoodStore.self) private var food
    @Environment(RepModel.self) private var reps
    @Environment(RestTimer.self) private var rest
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab = AppTab.home
    /// A short note after a link logged something, so it's clear it worked.
    @State private var linkNote: LinkNote?
    @State private var showingStart = false
    /// Chosen on the start sheet; begun once the sheet has closed so the two presentations don't clash.
    @State private var pendingStart: StartRequest?

    var body: some View {
        @Bindable var gym = gym
        @Bindable var ui = ui
        let inbox = LinkInbox.shared

        // A closure, not `set: select`: Swift 6.3 (Xcode 26.6) crashes emitting the thunk for the method reference.
        TabView(selection: Binding(get: { tab }, set: { select($0) })) {
            Tab("Home", systemImage: "house.fill", value: AppTab.home) {
                HomeTab(onStart: { select(.start) })
            }
            Tab("Plans", systemImage: "list.bullet.rectangle.portrait.fill", value: AppTab.plans) {
                PlansTab()
            }
            Tab("Start", systemImage: gym.activeWorkout == nil ? "plus.circle.fill" : "play.circle.fill", value: AppTab.start) {
                Color.clear
            }
            Tab("History", systemImage: "calendar", value: AppTab.history) {
                HistoryView()
            }
            Tab("Progress", systemImage: "chart.bar.fill", value: AppTab.progress) {
                ProgressTabView()
            }
        }
        // Scrolling down shrinks the tab bar, as in Apple's own apps, so lists get the room.
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: gym.activeWorkout != nil && !gym.isPresentingWorkout) {
            WorkoutAccessory()
        }
        .sheet(isPresented: $showingStart, onDismiss: {
            guard let request = pendingStart else { return }
            pendingStart = nil
            gym.start(name: request.name, exercises: request.exercises, restSeconds: request.restSeconds, planID: request.planID)
        }) {
            StartWorkoutSheet { request in
                pendingStart = request
                showingStart = false
            }
        }
        // A Live Activity switched back on in Settings starts without the rest; send it again.
        .onChange(of: ui.showingSettings) { _, showing in
            if !showing, let workout = gym.activeWorkout {
                gym.updateActive(workout, rest: rest.interval, restPaused: rest.pausedRemaining)
            }
        }
        .fullScreenCover(isPresented: $gym.isPresentingWorkout) {
            WorkoutFlowView()
        }
        .sheet(item: $ui.sheet) { sheet in
            switch sheet {
            case .cardio: CardioLogSheet()
            case .plates: PlateCalculatorSheet()
            case .timer: TimerSheet()
            case .report:
                NavigationStack {
                    RecapView(weekStart: Calendar.current.date(byAdding: .day, value: -1, to: gym.weekStart(.now)) ?? .now)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close", systemImage: "xmark") { ui.sheet = nil }
                            }
                        }
                }
            }
        }
        .onOpenURL { url in
            // Widgets, the Home Screen menu and shortcuts in the Shortcuts app all open overlo4d:// links.
            handle(url)
        }
        .overlay(alignment: .top) {
            if let linkNote {
                LinkNoteView(note: linkNote)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .id(linkNote.id)
            }
        }
        .sensoryFeedback(trigger: linkNote) { _, note in
            guard let note else { return nil }
            return note.failed ? .error : .success
        }
        .onChange(of: inbox.link) { takeLink() }
        .onAppear { takeLink() }
    }

    /// Acts on a link that came in through the Home Screen menu.
    private func takeLink() {
        guard let link = LinkInbox.shared.link else { return }
        LinkInbox.shared.link = nil
        note(open(link))
    }

    /// Runs a link. With Shortcuts' "Open X-Callback URL", the shortcut waits for this and then
    /// carries on: x-success gets what was done as `result`, x-error gets the reason.
    private func handle(_ url: URL) {
        let parsed = AppLinkRequest.parse(url)
        guard let request = parsed.request else {
            if let failure = parsed.failure,
               let back = AppLinkRequest.errorURL(failure, message: "Overlo4d can't open this link. Check it in Settings › Siri and Shortcuts.") {
                UIApplication.shared.open(back)
            }
            return
        }
        let outcome = open(request.link)
        let back: URL?
        switch outcome {
        case .shown: back = request.successURL(result: nil)
        case .done(let message): back = request.successURL(result: message)
        case .failed(let message): back = request.failureURL(message: message)
        }
        if let back {
            UIApplication.shared.open(back)
        } else {
            note(outcome)
        }
    }

    private func note(_ outcome: LinkOutcome) {
        let note: LinkNote
        switch outcome {
        case .shown: return
        case .done(let message): note = LinkNote(text: message, failed: false)
        case .failed(let message): note = LinkNote(text: message, failed: true)
        }
        Motion.animate(Motion.arrive) { linkNote = note }
        AccessibilityNotification.Announcement(note.text).post()
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            if linkNote?.id == note.id { Motion.animate { linkNote = nil } }
        }
    }

    @discardableResult
    private func open(_ link: AppLink) -> LinkOutcome {
        switch link {
        case .reps:
            tab = .home
            ui.showingReps = true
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
        case .food:
            tab = .home
            ui.showingFood = true
        case .train:
            tab = .home
        case .activeWorkout:
            if gym.activeWorkout != nil { gym.isPresentingWorkout = true } else { tab = .home }
        case .history:
            tab = .history
        case .start(let plan):
            if gym.activeWorkout != nil {
                gym.isPresentingWorkout = true
            } else if let plan {
                // A plan named in the link starts straight away; an unknown name opens the start sheet.
                if let index = AppLink.match(plan: plan, in: gym.plans.map(\.name)) {
                    gym.startWorkout(from: gym.plans[index])
                    return .done("Started \(gym.plans[index].name)")
                } else {
                    showingStart = true
                    return .failed("No plan called \(plan)")
                }
            } else {
                gym.startEmptyWorkout()
            }
        case .cardio: ui.sheet = .cardio
        case .plates: ui.sheet = .plates
        case .timer: ui.sheet = .timer
        case .report: ui.sheet = .report
        }
        return .shown
    }

    /// The centre tab opens the start sheet (or the running workout) instead of switching tabs.
    private func select(_ newTab: AppTab) {
        guard newTab == .start else { tab = newTab; return }
        if gym.activeWorkout != nil {
            gym.isPresentingWorkout = true
        } else {
            showingStart = true
        }
    }
}

/// A short note at the top after a link did something, such as a shortcut logging water.
struct LinkNote: Equatable {
    let id = UUID()
    let text: String
    let failed: Bool
}

struct LinkNoteView: View {
    let note: LinkNote

    var body: some View {
        Label(note.text, systemImage: note.failed ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
            .font(Typo.body(14, .semibold))
            .foregroundStyle(note.failed ? Theme.danger : Theme.good)
            .lineLimit(2)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .glassEffect(.regular, in: .capsule)
            .padding(.top, 6)
            .padding(.horizontal, 20)
    }
}

/// Bar above the tab bar while a workout is minimized. Between sets it becomes the rest timer:
/// a draining ring, the next exercise and the countdown, then a short green "Go" when it's up.
/// When the tab bar shrinks on scroll, it sits inline beside it with just the time.
struct WorkoutAccessory: View {
    @Environment(GymStore.self) private var gym
    @Environment(RestTimer.self) private var rest
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        if let workout = gym.activeWorkout {
            Button {
                gym.isPresentingWorkout = true
            } label: {
                HStack(spacing: 12) {
                    indicator
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(workout.name)
                            .font(Typo.title(15))
                            .lineLimit(1)
                        if placement != .inline {
                            Text(subtitle(workout))
                                .font(Typo.body(12))
                                .foregroundStyle(Theme.ink3)
                                .lineLimit(1)
                                .contentTransition(.numericText())
                        }
                    }
                    Spacer(minLength: 8)
                    time(workout)
                        .font(Typo.display(placement == .inline ? 19 : 22))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                }
                // The accessory has a fixed height, so very large text would be cut off.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .padding(.horizontal)
                .contentShape(.rect)
                .animation(Motion.standard, value: rest.isRunning)
                .animation(Motion.standard, value: rest.justFinished)
                .animation(Motion.standard, value: workout.completedSets.count)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the workout")
        }
    }

    @ViewBuilder private var indicator: some View {
        if rest.justFinished {
            Image(systemName: "bell.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.good)
                .symbolEffect(.bounce, value: rest.justFinished)
                .transition(.scale.combined(with: .opacity))
        } else if let interval = rest.interval {
            ProgressView(timerInterval: interval, countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(Theme.accent)
            .transition(.scale.combined(with: .opacity))
        } else if rest.isPaused {
            Image(systemName: "pause.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.ink3)
        } else {
            Circle().fill(Theme.good).frame(width: 8, height: 8)
                .transition(.scale.combined(with: .opacity))
        }
    }

    private func subtitle(_ workout: Workout) -> String {
        let done = workout.completedSets.count
        let total = workout.allSets.count
        guard rest.isRunning || rest.justFinished else { return "\(done) of \(total) sets" }
        let next = workout.exercises.upNext.flatMap { gym.exercise($0.exerciseID)?.name }
        let state = rest.justFinished ? "Rest over" : rest.isPaused ? "Rest paused" : "Rest"
        return next.map { "\(state) · Next: \($0)" } ?? state
    }

    @ViewBuilder private func time(_ workout: Workout) -> some View {
        if rest.justFinished {
            Text("Go").foregroundStyle(Theme.good)
        } else if let interval = rest.interval {
            Text(timerInterval: interval, countsDown: true)
                .foregroundStyle(Theme.accent)
                .multilineTextAlignment(.trailing)
                .frame(width: 56, alignment: .trailing)
        } else if let remaining = rest.pausedRemaining {
            Text(Duration.seconds(remaining.rounded(.up)).formatted(.time(pattern: .minuteSecond)))
                .foregroundStyle(Theme.ink3)
        } else {
            Text(workout.startedAt, style: .timer)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// Content of the full-screen workout cover: the live workout, then the summary once finished.
struct WorkoutFlowView: View {
    @Environment(GymStore.self) private var gym

    var body: some View {
        // A plain switch, not animated: the workout screen goes at once and the summary brings its own entrance.
        if let summary = gym.summaryWorkout {
            WorkoutSummaryView(workout: summary)
        } else if let workout = gym.activeWorkout {
            ActiveWorkoutView(initial: workout)
                .id(workout.id)
        } else {
            ScreenBackground()
        }
    }
}
