import Overlo4dCore
import SwiftUI

struct PlanListView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                ForEach(model.state.orderedPlans) { plan in
                    Button {
                        model.start(plan)
                    } label: {
                        VStack(alignment: .leading) {
                            if plan.id == model.state.upNextID {
                                Text("Up next").font(.caption2).foregroundStyle(.tint)
                            }
                            Text(plan.name).font(.headline)
                            Text(plan.exercises.count == 1 ? "1 exercise" : "\(plan.exercises.count) exercises")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .overlay {
                if model.state.plans.isEmpty {
                    ContentUnavailableView("No plans yet", systemImage: "iphone",
                                           description: Text("Make a plan in Overlo4d on your iPhone, then open the app once."))
                }
            }
            .navigationTitle("Overlo4d")
        }
    }
}
