import SwiftUI

@main
struct Overlo4dWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if model.session == nil { PlanListView() } else { WatchWorkoutView() }
            }
            .environment(model)
            // The phone's accent isn't sent; violet is Overlo4d's default.
            .tint(.purple)
        }
    }
}
