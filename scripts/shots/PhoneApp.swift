import Overlo4dKit
import SwiftUI
import WidgetKit

struct ShotContext {
    let state: WorkoutActivityAttributes.ContentState
    let attributes: WorkoutActivityAttributes
}

@main
struct ShotsApp: App {
    private let page = ProcessInfo.processInfo.environment["SHOT_PAGE"] ?? "training"

    init() { Typo.registerFonts() }

    var body: some Scene {
        WindowGroup {
            Page(page: page).preferredColorScheme(.light).statusBarHidden()
        }
    }
}

private let now = Date.now
private let calendar = Calendar.current

private var activity: ActivitySnapshot {
    let today = calendar.startOfDay(for: now)
    let dates = [-1, -3, -5, -8, -10, -12, -15, -17, -19, -22, -24, -29, -31, -36, -38, -43]
        .compactMap { calendar.date(byAdding: .day, value: $0, to: today)?.addingTimeInterval(18 * 3600) }
    return ActivitySnapshot(
        workoutDates: dates, weekStreak: 6,
        lastWorkout: .init(name: "Pull day", date: dates[0], duration: 3240, volume: 8420, sets: 18, records: 2),
        weeklyGoal: 4)
}

private var day: DayEntry {
    var entry = DayEntry.preview
    var snapshot = entry.day
    snapshot.sessions = [.init(date: calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now) ?? now, planName: "Push day")]
    snapshot.muscles = [("Chest", 20, 28), ("Triceps", 20, 10), ("Back", 30, 18), ("Biceps", 30, 6), ("Quads", 12, 60), ("Glutes", 12, 48)]
        .map { .init(name: $0.0, trainedAt: now.addingTimeInterval(-Double($0.1) * 3600), readyAt: now.addingTimeInterval(Double($0.2) * 3600)) }
    return DayEntry(date: now, day: snapshot, food: entry.food, activity: activity)
}

struct Tile<Content: View>: View {
    let name: String
    let family: WidgetFamily
    @ViewBuilder var content: Content

    var fixedSize: CGSize?

    private var size: CGSize {
        if let fixedSize { return fixedSize }
        return switch family {
        case .systemSmall: .init(width: 170, height: 170)
        case .systemMedium: .init(width: 364, height: 170)
        case .systemLarge: .init(width: 364, height: 382)
        case .accessoryCircular: .init(width: 76, height: 76)
        default: .init(width: 172, height: 76)
        }
    }
    private var home: Bool { [.systemSmall, .systemMedium, .systemLarge].contains(family) }

    var body: some View {
        VStack(spacing: 5) {
            content
                .environment(\.shotFamily, family)
                .padding(home ? 16 : 0)
                .frame(width: size.width, height: size.height)
                .background(home ? Theme.card : (family == .accessoryCircular ? Color.white.opacity(0.14) : .clear))
                .clipShape(.rect(cornerRadius: home ? 24 : (family == .accessoryCircular ? 38 : 0)))
                .environment(\.colorScheme, home ? .light : .dark)
            Text(name).font(.system(size: 11, weight: .medium)).foregroundStyle(.white)
        }
    }
}

struct Page: View {
    let page: String

    var body: some View {
        VStack(spacing: 12) {
            Text("\(title) · sample data").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            content
            Spacer(minLength: 0)
        }
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(red: 0.22, green: 0.24, blue: 0.36), Color(red: 0.09, green: 0.1, blue: 0.16)],
                                   startPoint: .top, endPoint: .bottom))
    }

    private var title: String {
        ["training": "Training week", "food": "Food", "reps": "Reps", "today": "Today and Recovery (new)", "sleep": "Sleep (new)",
         "dashboard": "Daily dashboard and Milestones (new)", "lock": "Lock Screen widgets", "live": "Workout Live Activity"][page] ?? page
    }

    @ViewBuilder
    private var content: some View {
        let training = TrainingEntry(date: now, snapshot: activity)
        let food = FoodWidgetEntry(date: now, food: .placeholder)
        let reps = RepsEntry(date: now, data: .preview)
        switch page {
        case "training":
            HStack(spacing: 16) {
                Tile(name: "Small", family: .systemSmall) { TrainingWidgetView(entry: training) }
                Tile(name: "Water (new)", family: .systemSmall) { WaterView(entry: day) }
            }
            Tile(name: "Medium", family: .systemMedium) { TrainingWidgetView(entry: training) }
            Tile(name: "Large", family: .systemLarge) { TrainingWidgetView(entry: training) }
        case "food":
            Tile(name: "Small", family: .systemSmall) { FoodWidgetView(entry: food) }
            Tile(name: "Medium", family: .systemMedium) { FoodWidgetView(entry: food) }
            Tile(name: "Large", family: .systemLarge) { FoodWidgetView(entry: food) }
        case "reps":
            Tile(name: "Large, big iPhone", family: .systemLarge) { RepsWidgetView(entry: reps) }
            Tile(name: "Large, small iPhone", family: .systemLarge, content: { RepsWidgetView(entry: reps) }, fixedSize: .init(width: 329, height: 345))
        case "today":
            HStack(spacing: 16) {
                Tile(name: "Today, small", family: .systemSmall) { TodayView(entry: day) }
                Tile(name: "Recovery, small", family: .systemSmall) { RecoveryView(entry: day) }
            }
            Tile(name: "Today, medium", family: .systemMedium) { TodayView(entry: day) }
            Tile(name: "Recovery, medium", family: .systemMedium) { RecoveryView(entry: day) }
        case "sleep":
            Tile(name: "Small", family: .systemSmall) { SleepWidgetView(entry: day) }
            Tile(name: "Medium", family: .systemMedium) { SleepWidgetView(entry: day) }
            Tile(name: "Large", family: .systemLarge) { SleepWidgetView(entry: day) }
        case "dashboard":
            Tile(name: "Dashboard, medium", family: .systemMedium) { DashboardView(entry: day) }
            Tile(name: "Dashboard, large", family: .systemLarge) { DashboardView(entry: day) }
            Tile(name: "Milestones, medium", family: .systemMedium) { MilestonesView(entry: day) }
        case "lock":
            ForEach(Array(["Training", "Food", "Reps"].enumerated()), id: \.offset) { index, name in
                HStack(spacing: 24) {
                    Tile(name: name, family: .accessoryCircular) { accessory(index, training, food, reps) }
                    Tile(name: name, family: .accessoryRectangular) { accessory(index, training, food, reps) }
                }
            }
            HStack(spacing: 24) {
                Tile(name: "Water (new)", family: .accessoryCircular) { WaterView(entry: day) }
                Tile(name: "Sleep (new)", family: .accessoryCircular) { SleepWidgetView(entry: day) }
                Tile(name: "Today (new)", family: .accessoryRectangular) { TodayView(entry: day) }
            }
        default:
            live
        }
    }

    @ViewBuilder
    private func accessory(_ index: Int, _ training: TrainingEntry, _ food: FoodWidgetEntry, _ reps: RepsEntry) -> some View {
        switch index {
        case 0: TrainingWidgetView(entry: training)
        case 1: FoodWidgetView(entry: food)
        default: RepsWidgetView(entry: reps)
        }
    }

    private func resting(from state: WorkoutActivityAttributes.ContentState) -> WorkoutActivityAttributes.ContentState {
        var resting = state
        resting.restStartedAt = now.addingTimeInterval(-30)
        resting.restEndsAt = now.addingTimeInterval(90)
        return resting
    }

    @ViewBuilder
    private var live: some View {
        let attributes = WorkoutActivityAttributes(workoutName: "Push day", startedAt: now.addingTimeInterval(-1425))
        let training = WorkoutActivityAttributes.ContentState(
            exerciseName: "Bench press", nextSet: "Set 3 of 4", nextTarget: "80 kg × 8", setsDone: 7, setsTotal: 18, restEndsAt: nil)
        let resting = resting(from: training)
        ForEach(Array([("During a set", training), ("Resting", resting)].enumerated()), id: \.offset) { _, item in
            let phase = item.1.phase(isStale: false)
            VStack(spacing: 5) {
                LockScreenActivityView(context: ShotContext(state: item.1, attributes: attributes), phase: phase)
                    .frame(width: 370)
                    .background(Theme.card, in: .rect(cornerRadius: 24))
                Text("Lock Screen: \(item.0.lowercased())").font(.system(size: 11)).foregroundStyle(.white)
            }
            VStack(spacing: 5) {
                ExpandedIsland(state: item.1, phase: phase, startedAt: attributes.startedAt)
                    .padding(18)
                    .frame(width: 370)
                    .background(.black, in: .rect(cornerRadius: 40))
                    .environment(\.colorScheme, .dark)
                Text("Dynamic Island: \(item.0.lowercased())").font(.system(size: 11)).foregroundStyle(.white)
            }
        }
    }
}
