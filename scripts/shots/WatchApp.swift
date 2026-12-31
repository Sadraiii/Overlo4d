import Overlo4dCore
import SwiftUI
import WidgetKit

@main
struct ShotsWatchApp: App {
    private let page = ProcessInfo.processInfo.environment["SHOT_PAGE"] ?? "plans"
    @State private var model: WatchModel

    init() {
        let page = ProcessInfo.processInfo.environment["SHOT_PAGE"] ?? "plans"
        func exercise(_ name: String, _ weight: Double) -> WatchExercise {
            WatchExercise(exerciseID: UUID(), name: name, restSeconds: 90,
                          sets: (0..<4).map { _ in WatchSet(weight: weight, reps: 8) })
        }
        let push = WatchPlan(id: UUID(), name: "Push day", exercises: [exercise("Bench press", 80), exercise("Overhead press", 45)])
        let pull = WatchPlan(id: UUID(), name: "Pull day", exercises: [exercise("Barbell row", 70)])
        let legs = WatchPlan(id: UUID(), name: "Leg day", exercises: [exercise("Squat", 100)])
        let state = WatchState(plans: [push, pull, legs], upNextID: push.id)
        UserDefaults.standard.set(try? JSONEncoder().encode(state), forKey: "watch.state")
        if page == "set" || page == "rest" {
            UserDefaults.standard.set(try? JSONEncoder().encode(WatchSession(plan: push, startedAt: .now)), forKey: "watch.session")
        } else {
            UserDefaults.standard.removeObject(forKey: "watch.session")
        }
        _model = State(initialValue: WatchModel())
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch page {
                case "plans": PlanListView()
                case "face":
                    VStack(spacing: 10) {
                        ForEach([WidgetFamily.accessoryCircular, .accessoryRectangular], id: \.self) { family in
                            ComplicationView()
                                .environment(\.shotFamily, family)
                                .frame(width: family == .accessoryCircular ? 50 : 160, height: 50)
                        }
                        Text("Watch face icons").font(.caption2).foregroundStyle(.secondary)
                    }
                default:
                    WatchWorkoutView().task { if page == "rest" { model.tick() } }
                }
            }
            .environment(model)
            .tint(.purple)
        }
    }
}
